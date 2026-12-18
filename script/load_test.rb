# frozen_string_literal: true

# A small load test with no dependencies beyond Ruby. It sends a realistic mix
# of anonymous traffic from many threads over keep-alive connections and
# reports requests per second and latency percentiles, overall and per kind.
#
#   ruby script/load_test.rb http://localhost:3000 [seconds=60] [threads=16]
#
# It measures the Rails server alone, with no CDN in front, so every public
# page is rendered by Rails. That is the worst case: in production the CDN
# answers most of these requests.
require "net/http"
require "json"
require "uri"

base = URI(ARGV.fetch(0) { abort "usage: ruby script/load_test.rb BASE_URL [seconds] [threads]" })
duration = Integer(ARGV.fetch(1, 60))
threads = Integer(ARGV.fetch(2, 16))
user_agent = "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36"
areas = %w[baneshwor koteshwor kalanki kirtipur chabahil boudha balaju maharajgunj budhanilkantha thamel
           patan jawalakhel thimi bhaktapur]

# Listing ids to visit, taken from the public API.
ids = areas.product(%w[nearest newest cheapest]).flat_map do |area, sort|
  response = Net::HTTP.get_response(URI.join(base, "/api/v1/search?area=#{area}&sort=#{sort}&limit=50"), "User-Agent" => user_agent)
  response.is_a?(Net::HTTPSuccess) ? JSON.parse(response.body).fetch("data").map { _1.fetch("id") } : []
end.uniq
abort "No listings found through /api/v1/search. Seed first: bin/rails perf:seed" if ids.empty?

# Weighted request mix: [kind, weight, path builder]
mix = [
  [ "near me search", 35, -> {
    lat = rand(27.64..27.75).round(3)
    lng = rand(85.28..85.40).round(3)
    "/ne/search?lat=#{lat}&lng=#{lng}&radius_km=#{[ 1, 3, 5, 10 ].sample}&sort=#{%w[nearest newest cheapest].sample}"
  } ],
  [ "area search", 20, -> { "/#{%w[ne en].sample}/search?area=#{areas.sample}&sort=#{%w[newest cheapest].sample}" } ],
  [ "listing page", 30, -> { "/ne/listings/#{ids.sample}" } ],
  [ "api search", 10, -> { "/api/v1/search?lat=#{rand(27.64..27.75).round(3)}&lng=#{rand(85.28..85.40).round(3)}&radius_km=3" } ],
  [ "home", 5, -> { "/ne" } ]
]
picker = mix.flat_map { |kind, weight, build| [ [ kind, build ] ] * weight }

results = Queue.new
deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + duration
workers = Array.new(threads) do
  Thread.new do
    http = Net::HTTP.new(base.host, base.port)
    http.use_ssl = base.scheme == "https"
    http.keep_alive_timeout = 30
    http.start
    while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
      kind, build = picker.sample
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      begin
        response = http.get(build.call, "User-Agent" => user_agent, "Accept" => "text/html,application/json")
        results << [ kind, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, response.code.to_i ]
      rescue StandardError => error
        results << [ kind, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, error.class.name ]
        http.finish rescue nil
        http.start
      end
    end
  end
end
workers.each(&:join)

rows = Array.new(results.size) { results.pop }
percentile = ->(times, p) { times.sort[((times.size - 1) * p).round] * 1000 }
report = lambda do |label, subset|
  times = subset.map { _1[1] }
  limited = subset.count { _1[2] == 429 }
  errors = subset.count { !_1[2].is_a?(Integer) || (_1[2] >= 400 && _1[2] != 429) }
  format("%-16s %7d req %8.1f req/s   p50 %6.1f ms   p95 %6.1f ms   p99 %6.1f ms   errors %d   rate-limited %d",
         label, subset.size, subset.size / duration.to_f, percentile.(times, 0.5), percentile.(times, 0.95),
         percentile.(times, 0.99), errors, limited)
end

puts "#{threads} threads for #{duration} s against #{base} (#{ids.size} listing ids)"
puts report.("all", rows)
rows.group_by(&:first).sort.each { |kind, subset| puts report.(kind, subset) }
failures = rows.reject { _1[2].is_a?(Integer) && (_1[2] < 400 || _1[2] == 429) }.map { _1[2] }.tally
puts "Failures: #{failures}" if failures.any?
# The JSON API allows 300 requests a minute per IP. This test comes from one IP,
# so 429s on "api search" are the limit working, not failures.
