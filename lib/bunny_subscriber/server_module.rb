module BunnySubscriber
  # ServerModule is extended onto the ServerEngine server process. It centralizes
  # systemd notifications so they originate from a single process instead of each
  # worker.
  #
  # Under systemd (Type=notify, NOTIFY_SOCKET set) the server is configured with
  # supervisor: false, so this module runs in the main PID that systemd tracks.
  # SdNotify is a no-op when NOTIFY_SOCKET is unset, so this module is harmless
  # outside of systemd.
  module ServerModule
    def before_run
      start_watchdog
      SdNotify.ready
    end

    def after_run
      SdNotify.stopping
      stop_watchdog
    end

    private

    def start_watchdog
      return unless SdNotify.watchdog?

      wd_usec = Integer(ENV['WATCHDOG_USEC'])
      interval = [wd_usec / 2, 1_000_000].max

      @watchdog_thread = Thread.new do
        loop do
          sleep(interval / 1_000_000.0)
          SdNotify.watchdog
        end
      end
    end

    def stop_watchdog
      return unless @watchdog_thread

      @watchdog_thread.kill
      @watchdog_thread = nil
    end
  end
end
