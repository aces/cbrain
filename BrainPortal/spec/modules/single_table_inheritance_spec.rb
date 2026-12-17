require 'rails_helper'

RSpec.describe CbrainExtensions::ActiveRecordExtensions::SingleTableInheritance do
  it "converts a user to a permitted sibling and retains its attributes" do
    user = NormalUser.new(:login => "alice")
    user.type = SiteManager.name
    converted = user.class_update
    expect(converted).to be_a(SiteManager)
    expect(converted.login).to eq("alice")
  end

  it "leaves an unrelated class request unconverted" do
    user = NormalUser.new
    user.type = Group.name
    expect(user.class_update).to equal(user)
  end

  it "honours the narrower file type list" do
    expect(SingleFile.valid_sti_change?(TextFile)).to be(true)
    expect(SingleFile.valid_sti_change?(FileCollection)).to be(false)
  end

  it "restricts conversion to the selected branch, with an optional root" do
    expect(User.valid_sti_change?(AdminUser, :root_class => NormalUser)).to be(false)
    expect(User.valid_sti_change?(NormalUser, :root_class => "UnknownModel")).to be(false)
    expect(User.valid_sti_change?(User)).to be(false)
    expect(User.valid_sti_change?(User, :include_root_class => true)).to be(true)
  end

  it "creates only allowed models with symbol or string keys" do
    expect(User.sti_new(:type => NormalUser.name)).to be_a(NormalUser)
    expect(User.sti_new("type" => NormalUser.name)).to be_a(NormalUser)
    expect(User.sti_new("type" => Group.name).type).to be_blank
  end

  it "keeps a loaded file within the original file family" do
    file = create(:single_file)
    loaded = Userfile.sti_load(file.id, :type => FileCollection.name)
    expect(loaded.type).to eq(file.type)
  end

  it "loads a permitted sibling without persisting the change" do
    user = create(:normal_user)
    expect(User.sti_load(user.id, :type => SiteManager.name)).to be_a(SiteManager)
    expect(User.find(user.id)).to be_a(NormalUser)
  end
end
