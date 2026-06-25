module BunnySubscriber
  module Worker
    def initialize
      @stop_flag = ServerEngine::BlockingFlag.new
      @watchdog_thread = nil
    end

    def run
      bunny_connection
      @conn.start
      channel = @conn.create_channel

      @consumer_instances = consumers.map do |consumer|
        consumer_instance = consumer.new(channel, logger)
        consumer_instance.start
        consumer_instance
      end

      start_watchdog
      SdNotify.ready

      sleep 5 until @stop_flag.set?
    end

    def stop
      unless @stop_flag.set?
        SdNotify.stopping
        stop_watchdog
        @consumer_instances.each(&:stop)
        @conn.close
      end
      @stop_flag.set!
    end

    def bunny_connection
      options = Configuration.instance.bunny_options.to_h
      @conn = Bunny.new(options)
    end

    def consumers
      consumer_options = Configuration.instance.consumer_options
      string_classes = consumer_options.consumer_classes ||
                       Consumer::CLASSES
      string_classes.map do |consumer_string_class|
        if consumer_string_class.is_a? Class
          consumer_string_class
        else
          Object.const_get(consumer_string_class)
        end
      end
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
