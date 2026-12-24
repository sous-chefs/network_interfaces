# frozen_string_literal: true

module NetworkInterfacesCookbook
  module Helpers
    DEFAULT_INTERFACES_CONTENT = <<~INTERFACES
      auto lo
      iface lo inet loopback
    INTERFACES

    SOURCE_MARKER = '# The following was added by the Chef network_interfaces cookbook:'

    def interfaces_content(path, source_glob)
      content = ::File.exist?(path) ? ::File.read(path) : DEFAULT_INTERFACES_CONTENT
      separator = content.empty? || content.end_with?("\n") ? '' : "\n"
      "#{content}#{separator}#{SOURCE_MARKER}\nsource #{source_glob}\n"
    end

    def source_line_present?(path, source_glob)
      ::File.exist?(path) && ::File.read(path).match?(source_line_pattern(source_glob))
    end

    def remove_interfaces_source(path, source_glob)
      pattern = source_line_pattern(source_glob)
      ::File.readlines(path).each_with_object([]) do |line, remaining|
        if pattern.match?(line)
          remaining.pop if remaining.last&.chomp == SOURCE_MARKER
        else
          remaining << line
        end
      end.join
    end

    def fragment_directory_removable?(path, purge)
      !::File.symlink?(path) && ::File.directory?(path) && (purge || ::Dir.empty?(path))
    end

    def source_line_pattern(source_glob)
      /^[ \t]*source[ \t]+#{Regexp.escape(source_glob)}[ \t]*\r?$/
    end

    def without_auto_interface(content, device)
      content.lines.filter_map do |line|
        directive, *interfaces = line.split
        next line unless directive == 'auto' && interfaces.include?(device)

        remaining = interfaces.reject { |interface| interface == device }
        "auto #{remaining.join(' ')}\n" unless remaining.empty?
      end.join
    end

    def interface_type
      if new_resource.bootproto == 'dhcp'
        'dhcp'
      elsif new_resource.type
        new_resource.type
      elsif new_resource.target
        'static'
      else
        'manual'
      end
    end

    def normalized_option(value)
      return ['none'] if value == true
      return if value == false

      value
    end

    def up_down_commands
      {
        pre_up: Array(new_resource.pre_up),
        up: Array(new_resource.up),
        post_up: Array(new_resource.post_up),
        pre_down: Array(new_resource.pre_down),
        down: Array(new_resource.down),
        post_down: Array(new_resource.post_down),
      }
    end
  end
end
