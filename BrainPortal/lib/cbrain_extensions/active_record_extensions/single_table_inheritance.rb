
#
# CBRAIN Project
#
# Copyright (C) 2008-2012
# The Royal Institution for the Advancement of Learning
# McGill University
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.
#

module CbrainExtensions #:nodoc:
  module ActiveRecordExtensions #:nodoc:

    # ActiveRecord extensions to handle loading and saving STI models.
    # Mainly to load and create objects so they are of their actual STI
    # +type+, and to get around automatic appending of type to DB queries.
    module SingleTableInheritance

      Revision_info=CbrainFileRevision[__FILE__] #:nodoc:

      def self.included(includer) #:nodoc:
        includer.class_eval do
          extend ClassMethods

          class << self
            unless method_defined? :__old_unscoped__

              alias :__old_unscoped__ :unscoped

              # The +unscoped+ method will remove type conditions as well if
              # instructed to do so.
              def unscoped(*args, &block)
                old_finder_needs_type_condition = @finder_needs_type_condition
                @finder_needs_type_condition = :false if @__unscope_type_condition__
                __old_unscoped__(*args, &block)
              ensure
                @finder_needs_type_condition = old_finder_needs_type_condition
              end

              # Returns the list of subclasses, including self
              def sti_descendants
                [ self ] + self.descendants
              end

              # Returns the list of subclasses names, including self
              def sti_descendant_names
                sti_descendants.map(&:name)
              end

            end
          end
        end
      end

      # Within the block given, the +unscoped+
      # method will remove type conditions as well.
      #
      #    minc = MincFile.first
      #    minc.unscope_type_condition do |m|
      #      m.name = "I am minc"
      #      m.save
      #    end
      def unscope_type_condition
        self.class.unscope_type_condition do
          yield(self)
        end
      end

      # Subsequent calls to +unscoped+ with this object
      # WILL NOT include type conditions.
      def unscope_type_condition!
        @__unscope_type_condition__ = true
      end

      # Subsequent calls to +unscoped+ with this object
      # NOT include type conditions.
      def scope_type_condition!
        @__unscope_type_condition__ = false
      end

      # Change class to the variable set in type.
      def class_update(options = {})
        old_class = self.class.to_s
        new_class = self.type.to_s
        return self if old_class == new_class

        if (klass = self.class.allowed_sti_class(new_class, options))
          new_object = klass.new
          instance_variables.each do |var|
            new_object.instance_variable_set(var, instance_variable_get(var))
          end
          new_object.unscope_type_condition!
        else
          new_object = self
        end

        new_object
      end

      # Redefine persistence methods to check if
      # type condition should be applied.
      [:reload, :destroy, :delete].each do |m|
        define_method(m) do |*args|
          if @__unscope_type_condition__
            unscope_type_condition do
              super(*args)
            end
          else
            super(*args)
          end
        end
      end

      private

      def create_or_update(**args) #:nodoc:
        if @__unscope_type_condition__
          unscope_type_condition do
            super
          end
        else
          super
        end
      end

      module ClassMethods

        # Find the root of this branch of the STI hierarchy.
        def sti_root_class
          return nil unless self < ::ApplicationRecord
          return class_variable_get("@@__sti_root_class__") if class_variable_defined?("@@__sti_root_class__")

          if self.superclass == ::ApplicationRecord
            root_class = self
          else
            root_class = ancestors.find{ |c| c.is_a?(Class) && c.superclass == ::ApplicationRecord }
          end
          root_class.class_variable_set("@@__sti_root_class__", root_class)

          root_class
        end

        # Returns true if changing the class of an object from
        # +self+ to +klass+ would be valid.
        #
        # By default, a valid change is to another subclass of
        # of the same sti_root_class. However, if the +root_class+
        # option is defined, the given class will be used as the
        # root of a valid tree.
        def valid_sti_change?(klass, options = {})
          !allowed_sti_class(klass, options).nil?
        end

        # Resolve names only against loaded models in this STI hierarchy.
        def allowed_sti_class(klass, options = {})
          root = sti_root_class
          classes = root.sti_descendants
          candidate = classes.find { |model| model.name == klass.to_s }
          return unless candidate

          if options[:root_class]
            root = classes.find { |model| model.name == options[:root_class].to_s }
            return unless root && candidate <= root
          end

          if respond_to?(:valid_sti_types)
            return unless valid_sti_types.include?(candidate.name)
          elsif candidate == root && !options[:include_root_class]
            return
          end
          candidate
        end

        # Perform operations in the block provided
        # without adding type information to queries.
        def unscope_type_condition
          @__unscope_type_condition__ = true
          yield
        ensure
          @__unscope_type_condition__ = false
        end

        # Create a new object with attributes set by +params+.
        # Object will be instantiated with class defined by
        # params[:type], if it's valid.
        #
        # The only option currently accepted is :include_root_class,
        # which considers the sti_root_class to be among the
        # valid types.
        def sti_new(params = {}, options = {})
          prepare_sti_object(nil, params, options)
        end

        # Fetch a record from the database, set its
        # attributes using +params+, and set the class
        # to whatever's in params[:type], if it's
        # provided.
        #
        # The only option currently accepted is :include_root_class,
        # which considers the sti_root_class to be among the
        # valid types.
        def sti_load(id, params = {}, options = {})
          prepare_sti_object(id, params, options)
        end

        private

        # Keep the type out of mass assignment, including string-keyed parameters.
        def prepare_sti_object(id, params = {}, options = {})
          type = params[:type] || params["type"]
          klass = allowed_sti_class(type, options) if type
          if id
            object = sti_root_class.find(id)
            if klass && object.class.valid_sti_change?(klass, options)
              object.type = klass.name
              object = object.class_update(options)
            end
          else
            object = (klass || sti_root_class).new
          end
          object.attributes = params.except(:type, "type")
          object.unscope_type_condition!

          object
        end

      end

    end
  end
end
