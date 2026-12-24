# frozen_string_literal: true

require 'spec_helper'

describe 'network_interfaces' do
  step_into :network_interfaces
  platform 'debian', '12'

  context 'with a static interface' do
    recipe do
      network_interfaces 'eth1' do
        target '192.0.2.10'
        mask '255.255.255.0'
        gateway '192.0.2.1'
        reload_interface false
      end
    end

    it { is_expected.to edit_append_if_no_line('insert auto for eth1') }
    it { is_expected.to create_template('/etc/network/interfaces.d/eth1') }
    it { is_expected.to render_file('/etc/network/interfaces.d/eth1').with_content(/iface eth1 inet static/) }
    it { is_expected.to render_file('/etc/network/interfaces.d/eth1').with_content(/address 192\.0\.2\.10/) }
    it { is_expected.to render_file('/etc/network/interfaces.d/eth1').with_content(/gateway 192\.0\.2\.1/) }
  end

  context 'with vlan and bridge properties' do
    recipe do
      network_interfaces 'eth1.100' do
        vlan_dev 'eth1'
        bridge true
        metric 100
        reload_interface false
      end
    end

    it { is_expected.to install_package('vlan') }
    it { is_expected.to install_package('ifmetric') }
    it { is_expected.to install_package('bridge-utils') }
    it { is_expected.to render_file('/etc/network/interfaces.d/eth1.100').with_content(/bridge_ports none/) }
    it { is_expected.to render_file('/etc/network/interfaces.d/eth1.100').with_content(/metric 100/) }
  end

  context 'with a bonded VLAN and repeated options' do
    recipe do
      network_interfaces 'enp2s0.42' do
        bond %w(eth2 eth3)
        network '192.0.2.0'
        pre_up %w(first second)
        post_down 'cleanup'
        custom('characteristic' => %w(first second), scope: 'global')
        reload_interface false
      end
    end

    it { is_expected.to install_package('ifenslave') }
    it { is_expected.to install_package('vlan') }
    it { is_expected.to render_file('/etc/network/interfaces.d/enp2s0.42').with_content(/network 192\.0\.2\.0/) }
    it { is_expected.to render_file('/etc/network/interfaces.d/enp2s0.42').with_content(/pre-up first\n  pre-up second/) }
    it { is_expected.to render_file('/etc/network/interfaces.d/enp2s0.42').with_content(/post-down cleanup/) }
    it { is_expected.to render_file('/etc/network/interfaces.d/enp2s0.42').with_content(/characteristic first\n  characteristic second\n  scope global/) }
  end

  context 'with distinct configuration and device names' do
    recipe do
      network_interfaces 'interface configuration' do
        device 'eth2'
        filename 'custom-fragment'
        interfaces_dir '/tmp/alternate-interfaces'
        onboot false
      end
    end

    it { is_expected.to create_template('/tmp/alternate-interfaces/custom-fragment') }
    it { is_expected.to nothing_file('/tmp/alternate-interfaces/00interfaces') }
    it do
      is_expected.to nothing_execute('if_up interface configuration').with(
        command: 'ifdown -i /tmp/alternate-interfaces/custom-fragment -- eth2 && ifup -i /tmp/alternate-interfaces/custom-fragment -- eth2'
      )
    end
  end

  context 'when removing an interface' do
    recipe do
      network_interfaces 'eth1' do
        reload_interface false
        action :remove
      end
    end

    it { is_expected.to delete_file('/etc/network/interfaces.d/eth1') }
    it { is_expected.to nothing_execute('if_down eth1') }
    it { is_expected.to nothing_file('/etc/network/interfaces.d/00interfaces') }
  end
end
