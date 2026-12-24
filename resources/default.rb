# frozen_string_literal: true

require 'shellwords'

provides :network_interfaces
unified_mode true

default_action :save

property :device, String, name_property: true
property :interfaces_dir, String, default: '/etc/network/interfaces.d'
property :filename, String, default: lazy { name }, callbacks: { 'must be a fragment filename' => ->(value) { value.match?(%r{\A[^\s/\x00]+\z}) && !%w(. .. 00interfaces).include?(value) } }
property :family, String, default: 'inet'
property :type, String
property :bridge, [TrueClass, FalseClass, Array]
property :bridge_stp, [true, false]
property :bond, [TrueClass, FalseClass, Array]
property :bond_mode, String
property :vlan_dev, String
property :onboot, [true, false], default: true
property :bootproto, String
property :target, String
property :gateway, String
property :metric, Integer
property :mtu, Integer
property :mask, String
property :network, String
property :broadcast, String
property :pre_up, [String, Array]
property :up, [String, Array]
property :post_up, [String, Array]
property :pre_down, [String, Array]
property :down, [String, Array]
property :post_down, [String, Array]
property :custom, Hash
property :hotplug, [true, false], default: false
property :reload_interface, [true, false], default: true

action :save do
  if new_resource.vlan_dev || new_resource.device.match?(/\A[^\s.][^\s]*\.\d+\z/)
    package 'vlan'
    modules '8021q'
  end

  if new_resource.bond
    package 'ifenslave'
    modules 'bonding'
  end

  package 'ifmetric' if new_resource.metric
  package 'bridge-utils' if new_resource.bridge

  auto_path = ::File.join(new_resource.interfaces_dir, '00interfaces')
  fragment = ::File.join(new_resource.interfaces_dir, new_resource.filename)
  target = Shellwords.join(['-i', fragment, '--', new_resource.device])

  execute "if_up #{new_resource.name}" do
    command "ifdown #{target} && ifup #{target}"
    only_if { new_resource.reload_interface && shell_out('ifup', '-n', '-i', fragment, '--', new_resource.device).exitstatus.zero? }
    action :nothing
  end

  if new_resource.onboot
    append_if_no_line "insert auto for #{new_resource.device}" do
      line "auto #{new_resource.device}"
      path auto_path
    end
  else
    remove_auto_interface(auto_path)
  end

  template fragment do
    cookbook 'network_interfaces'
    source 'interfaces.erb'
    owner 'root'
    group 'root'
    mode '0644'
    variables(
      device: new_resource.device,
      type: interface_type,
      auto: new_resource.onboot,
      family: new_resource.family,
      address: new_resource.target,
      network: new_resource.network,
      netmask: new_resource.mask,
      gateway: new_resource.gateway,
      broadcast: new_resource.broadcast,
      bridge_ports: normalized_option(new_resource.bridge),
      bridge_stp: new_resource.bridge_stp,
      vlan_dev: new_resource.vlan_dev,
      bond_slaves: normalized_option(new_resource.bond),
      bond_mode: new_resource.bond_mode,
      metric: new_resource.metric,
      mtu: new_resource.mtu,
      up_down_cmd: up_down_commands,
      custom: new_resource.custom,
      hotplug: new_resource.hotplug
    )
    verify do |candidate|
      !new_resource.reload_interface || shell_out('ifquery', '-i', candidate, '--', new_resource.device).exitstatus.zero?
    end
    notifies :run, "execute[if_up #{new_resource.name}]", :immediately
  end
end

action :remove do
  auto_path = ::File.join(new_resource.interfaces_dir, '00interfaces')
  fragment = ::File.join(new_resource.interfaces_dir, new_resource.filename)
  target = Shellwords.join(['-i', fragment, '--', new_resource.device])

  execute "if_down #{new_resource.name}" do
    command "ifdown #{target}"
    only_if { new_resource.reload_interface && ::File.exist?(fragment) }
  end

  file fragment do
    action :delete
  end

  remove_auto_interface(auto_path)
end

action_class do
  include NetworkInterfacesCookbook::Helpers

  def remove_auto_interface(path)
    file path do
      content lazy { without_auto_interface(::File.read(path), new_resource.device) }
      only_if { ::File.file?(path) }
    end
  end
end
