require 'test_helper'
require 'socket'
require 'tmpdir'
require 'fileutils'

class SdNotifyTest < Minitest::Test
  def setup
    @original_notify_socket = ENV['NOTIFY_SOCKET']
    @original_watchdog_usec = ENV['WATCHDOG_USEC']
    @original_watchdog_pid = ENV['WATCHDOG_PID']
    ENV.delete('NOTIFY_SOCKET')
    ENV.delete('WATCHDOG_USEC')
    ENV.delete('WATCHDOG_PID')
  end

  def teardown
    ENV['NOTIFY_SOCKET'] = @original_notify_socket
    ENV['WATCHDOG_USEC'] = @original_watchdog_usec
    ENV['WATCHDOG_PID'] = @original_watchdog_pid
  end

  def test_notify_returns_nil_without_socket
    assert_nil BunnySubscriber::SdNotify.notify('READY=1')
  end

  def test_ready_returns_nil_without_socket
    assert_nil BunnySubscriber::SdNotify.ready
  end

  def test_stopping_returns_nil_without_socket
    assert_nil BunnySubscriber::SdNotify.stopping
  end

  def test_watchdog_returns_nil_without_socket
    assert_nil BunnySubscriber::SdNotify.watchdog
  end

  def test_watchdog_false_without_env
    refute BunnySubscriber::SdNotify.watchdog?
  end

  def test_watchdog_false_with_zero_usec
    ENV['WATCHDOG_USEC'] = '0'
    refute BunnySubscriber::SdNotify.watchdog?
  end

  def test_watchdog_false_with_invalid_usec
    ENV['WATCHDOG_USEC'] = 'not a number'
    refute BunnySubscriber::SdNotify.watchdog?
  end

  def test_watchdog_true_with_usec_only
    ENV['WATCHDOG_USEC'] = '1000000'
    assert BunnySubscriber::SdNotify.watchdog?
  end

  def test_watchdog_true_when_pid_matches
    ENV['WATCHDOG_USEC'] = '1000000'
    ENV['WATCHDOG_PID'] = $$.to_s
    assert BunnySubscriber::SdNotify.watchdog?
  end

  def test_watchdog_false_when_pid_differs
    ENV['WATCHDOG_USEC'] = '1000000'
    ENV['WATCHDOG_PID'] = ($$ + 1).to_s
    refute BunnySubscriber::SdNotify.watchdog?
  end

  def test_notify_writes_to_unix_socket
    path = Dir.mktmpdir('sd_notify_test')
    socket_path = File.join(path, 'notify.sock')

    server = Socket.new(Socket::AF_UNIX, Socket::SOCK_DGRAM, 0)
    server.bind(Socket.sockaddr_un(socket_path))

    ENV['NOTIFY_SOCKET'] = socket_path

    received = nil
    reader = Thread.new do
      data, _ = server.recvfrom(64)
      received = data
    end

    BunnySubscriber::SdNotify.ready

    reader.join(1)

    assert_equal 'READY=1', received
  ensure
    server&.close
    FileUtils.rm_rf(path) if path
  end
end
