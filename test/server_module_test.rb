require 'test_helper'
require 'socket'
require 'tmpdir'
require 'fileutils'

class ServerModuleTest < Minitest::Test
  class DummyServer
    include BunnySubscriber::ServerModule
  end

  def setup
    @original_notify_socket = ENV['NOTIFY_SOCKET']
    @original_watchdog_usec = ENV['WATCHDOG_USEC']
    @original_watchdog_pid = ENV['WATCHDOG_PID']
    ENV.delete('NOTIFY_SOCKET')
    ENV.delete('WATCHDOG_USEC')
    ENV.delete('WATCHDOG_PID')
    @server = DummyServer.new
  end

  def teardown
    ENV['NOTIFY_SOCKET'] = @original_notify_socket
    ENV['WATCHDOG_USEC'] = @original_watchdog_usec
    ENV['WATCHDOG_PID'] = @original_watchdog_pid
  end

  def test_before_run_sends_ready
    socket_path, server = setup_notify_socket

    ENV['NOTIFY_SOCKET'] = socket_path
    @server.before_run

    data, = server.recvfrom(64)
    assert_equal 'READY=1', data
  ensure
    @server.send(:stop_watchdog) if @server.instance_variable_get(:@watchdog_thread)
    server&.close
    FileUtils.rm_rf(@tmpdir) if @tmpdir
  end

  def test_after_run_sends_stopping
    socket_path, server = setup_notify_socket

    ENV['NOTIFY_SOCKET'] = socket_path
    @server.after_run

    data, = server.recvfrom(64)
    assert_equal 'STOPPING=1', data
  ensure
    server&.close
    FileUtils.rm_rf(@tmpdir) if @tmpdir
  end

  def test_before_run_starts_watchdog_when_usec_set
    ENV['WATCHDOG_USEC'] = '1000000'

    @server.before_run

    refute_nil @server.instance_variable_get(:@watchdog_thread)
  ensure
    @server.send(:stop_watchdog)
  end

  def test_before_run_does_not_start_watchdog_without_usec
    @server.before_run

    assert_nil @server.instance_variable_get(:@watchdog_thread)
  end

  def test_after_run_stops_watchdog
    ENV['WATCHDOG_USEC'] = '1000000'

    @server.before_run
    thread = @server.instance_variable_get(:@watchdog_thread)
    refute_nil thread

    @server.after_run

    assert_nil @server.instance_variable_get(:@watchdog_thread)
    thread.join
    refute thread.alive?
  end

  private

  def setup_notify_socket
    @tmpdir = Dir.mktmpdir('server_module_test')
    socket_path = File.join(@tmpdir, 'notify.sock')
    server = Socket.new(Socket::AF_UNIX, Socket::SOCK_DGRAM, 0)
    server.bind(Socket.sockaddr_un(socket_path))
    [socket_path, server]
  end
end
