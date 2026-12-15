# Run from Mobile root. Read the committed artifact, never start the server.
require 'json'
require 'digest'
require 'open3'

commit = 'ccc4d3ccb622fcaf3e2706e0abb870b43c805aac'
source = 'docs/api/openapi-0.4.0.json'
raw, status = Open3.capture2('git', '-C', 'MileafServer', 'show', "#{commit}:#{source}")
abort 'Server artifact unavailable' unless status.success?
spec = JSON.parse(raw)
schemas = {}
visit = lambda do |node|
  case node
  when Hash
    if node.key?('$ref')
      name = node['$ref'].split('/').last
      unless schemas.key?(name)
        schemas[name] = spec.fetch('components').fetch('schemas').fetch(name)
        visit.call(schemas[name])
      end
    end
    node.each_value { |child| visit.call(child) }
  when Array
    node.each { |child| visit.call(child) }
  end
end
routes = %w[battery-history activity-timeline vehicle-observations/latest environment-history software-updates]
paths = ['/v1/meta'] + routes.map { |route| "/v1/vehicles/{vehicle_id}/#{route}" }
spec['paths'] = paths.to_h { |path| [path, {'get' => spec['paths'].fetch(path).fetch('get')}] }
visit.call(spec['paths'])
spec['components']['schemas'] = schemas.sort.to_h
slice = JSON.pretty_generate(spec) + "\n"
base = 'docs/contracts/openapi-owner-0.4.0'
File.write("#{base}.json", slice)
metadata = {
  serverCommit: commit, serverVersion: spec['info']['version'], source: "MileafServer/#{source}",
  sourceSha256: Digest::SHA256.hexdigest(raw), sha256: Digest::SHA256.hexdigest(slice),
  exportMethod: 'ruby tool/freeze_owner_contract.rb',
  generate: "tool/flutterw dart tool/generate_auth_contract.dart --strict --spec=#{base}.json lib/src/owner_contract.g.dart OwnerCapabilities " +
    schemas.keys.grep(/^OwnerResult_/).sort.join(' ')
}
File.write("#{base}-source.json", JSON.pretty_generate(metadata) + "\n")
