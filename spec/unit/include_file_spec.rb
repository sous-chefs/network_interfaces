# frozen_string_literal: true

require 'tmpdir'
require_relative '../../libraries/default'

describe NetworkInterfacesCookbook::Helpers do
  subject(:helper) { Object.new.extend(described_class) }

  around do |example|
    Dir.mktmpdir do |directory|
      @directory = directory
      @path = File.join(directory, 'interfaces')
      example.run
    end
  end

  let(:glob) { '/etc/network/interfaces.d/*' }

  it 'preserves all existing whitespace when appending to a file' do
    original = "auto lo  \n\n\n"
    File.write(@path, original)
    expect(helper.interfaces_content(@path, glob)).to start_with(original)
  end

  it 'only removes the matching source and its adjacent cookbook marker' do
    remaining = "# an operator comment\nsource #{glob}.backup\nauto lo\n"
    File.write(@path, "#{remaining}#{described_class::SOURCE_MARKER}\n\tsource\t#{glob}  \n")
    expect(helper.source_line_present?(@path, glob)).to be true
    expect(helper.remove_interfaces_source(@path, glob)).to eq(remaining)
  end

  it 'preserves populated directories unless purge is requested' do
    expect(helper.fragment_directory_removable?(@directory, false)).to be true
    File.write(@path, 'operator fragment')
    expect(helper.fragment_directory_removable?(@directory, false)).to be false
    expect(helper.fragment_directory_removable?(@directory, true)).to be true

    link = File.join(@directory, 'symlink')
    File.symlink(@directory, link)
    expect(helper.fragment_directory_removable?(link, true)).to be false
  end
end
