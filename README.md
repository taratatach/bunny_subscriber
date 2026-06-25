# BunnySubscriber

Simple RabbitMQ subscriber for ruby and rails applications using [Bunny](https://github.com/ruby-amqp/bunny). Heavily inspired by [Sneakers](https://github.com/jondot/sneakers), it provides a simple way to connect to RabbitMQ as a subscriber. But its goal is not to be a background job processing framework; just a subscriber to connect to other services that use RabbitMQ. For this reason `BunnySubscriber` does not provide a way to enqueue jobs, nor does it have scheduling jobs or retries with configurable times. If you want this features, `BunnySubscriber` works great with other background job processing tools, like `Sidekiq` or `Resque`. Or you can just use `Sneakers` directly.

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'bunny_subscriber'
```

## Basic usage

To add a consumer, just include the module `BunnySubscriber::Consumer`, and define the method `process_event`:
```ruby
class SomeConsumer
  include BunnySubscriber::Consumer

  subscriber_options queue_name: 'some.rabbit.queue'

  def process_event(message)
    # Do some work
  end
end
```

To start the server, just run:
```
bundle exec bunny_subscriber
```

## Configuration

By default, `BunnySubscriber` loads the file `./config/bunny_subscriber.yml` for configurations. But that path can be specified on the command line as follows:
```
bundle exec bunny_subscriber -c some/path.yml
```

The options available in the yaml, by environment, are:
```yml
default: &default
  host: 127.0.0.1
  port: 5672
  user: guest
  pass: guest
  vhost: /
  heartbeat: 30
  consumer_classes: 
    - SomeConsumer
development:
  <<: *default
  workers: 2

production:
  <<: *default
  host: some.host
  vhost: /other
  user: <%= ENV['user_in_env'] %>
  pass: <%= ENV['password_in_env'] %>
  workers: 5
  daemonize: true
```
|Parameter name|Type|Description|Default|
|---|---|---|---|
|host|String|RabbitMQ host|127.0.0.1|
|port|Integer|RabbitMQ port|5672|
|user|String|RabbitMQ user|guest|
|pass|String|RabbitMQ password|guest|
|vhost|String|RabbitMQ virtual host|/|
|heartbeat|Integer|Standard RabbitMQ server heartbeat||
|workers|Integer|Number of process (not threads) that runs the server|1|
|daemonize|Boolean|Run server in background or not|false|
|logger_path|String|Logger output file when running as daemon|./log/bunny_subscriber.log|
|pid_path|String|File that saves the current process master id|./pids/bunny_subscriber.pid|
|boot_path|String|Path to a ruby script that initialize the environment. The default works for a Rails app|./config/environment|
|consumer_classes|Array|Specified which consumers you want to consider|All defined consummers|

## Command line options

For all the command line options, run:
```
bundle exec bunny_subscriber --help
```

## Using without Rails

By default, `BunnySubscriber` works with Rails. If you want to use it without Rails, or do not want to load the entire Rails environment (usefull if you want to create consumers that only enqueue jobs using other frameworks), just change the `boot_path` and load what you want in that script.

## systemd integration

`BunnySubscriber` notifies systemd of its state through `sd_notify(3)`: it sends
`READY=1` once the server has started, `STOPPING=1` when shutting down, and
`WATCHDOG=1` pings at half the configured `WatchdogSec` interval.

Detection is automatic: when systemd starts the service with `Type=notify` it
sets the `NOTIFY_SOCKET` environment variable. `BunnySubscriber` detects it and
runs without its internal supervisor process, so the notifications come from the
main PID systemd tracks (the default `NotifyAccess=main` is enough). Without
`NOTIFY_SOCKET` the internal supervisor is kept, preserving ServerEngine's
auto-restart of a crashed server process.

```ini
[Service]
Type=notify
WatchdogSec=30
Restart=on-failure
ExecStart=/usr/bin/bundle exec bunny_subscriber -e production
```

|Directive|Required|Reason|
|---|---|---|
|`Type=notify`|Yes|Waits for `READY=1` before considering the service started.|
|`Restart`|Recommended|Restarts the service if the main process crashes (ServerEngine's supervisor is disabled under systemd).|
|`WatchdogSec`|Optional|Enables the watchdog; the service is restarted if no ping is received within the interval.|

Do **not** enable `daemonize: true` when running under `Type=notify`: systemd
must follow the main PID directly. Let systemd handle backgrounding and the pid
file instead.


## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/Beetrack/bunny_subscriber.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
