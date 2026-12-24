# frozen_string_literal: true

describe 'managed auto entries' do
  let(:helpers) do
    namespace = Module.new
    path = File.expand_path('../../libraries/default.rb', __dir__)
    namespace.module_eval(File.read(path), path)
    Object.new.extend(namespace::NetworkInterfacesCookbook::Helpers)
  end

  it 'removes only the matching interface from each auto line' do
    content = "# auto eth1\nauto eth1.4 eth10 eth1x4\nauto eth1.4\nallow-hotplug eth1.4\n"
    expected = "# auto eth1\nauto eth10 eth1x4\nallow-hotplug eth1.4\n"

    expect(helpers.without_auto_interface(content, 'eth1.4')).to eq(expected)
    expect(helpers.without_auto_interface(expected, 'eth1.4')).to eq(expected)
  end
end
