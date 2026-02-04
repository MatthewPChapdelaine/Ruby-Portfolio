module PkgMgr
  class Registry
    def initialize
      @packages = seed_packages
    end

    def find_package(name, version = nil)
      pkg_versions = @packages[name]
      return nil unless pkg_versions

      if version
        pkg_versions.find { |p| p.version == version }
      else
        pkg_versions.max_by { |p| Semantic::Version.new(p.version) }
      end
    end

    def find_versions(name)
      @packages[name] || []
    end

    def available_versions(name, constraint)
      versions = find_versions(name)
      versions.select { |pkg| Resolver.satisfies?(pkg.version, constraint) }
    end

    private

    def seed_packages
      {
        'http-client' => [
          Package.new(name: 'http-client', version: '2.1.0', description: 'HTTP client library', dependencies: { 'uri-parser' => '^1.0.0' }),
          Package.new(name: 'http-client', version: '2.0.5', description: 'HTTP client library', dependencies: { 'uri-parser' => '^1.0.0' }),
          Package.new(name: 'http-client', version: '1.9.0', description: 'HTTP client library', dependencies: {})
        ],
        'json-parser' => [
          Package.new(name: 'json-parser', version: '3.2.1', description: 'Fast JSON parser', dependencies: {}),
          Package.new(name: 'json-parser', version: '3.1.0', description: 'Fast JSON parser', dependencies: {}),
          Package.new(name: 'json-parser', version: '2.5.0', description: 'JSON parser', dependencies: {})
        ],
        'logger' => [
          Package.new(name: 'logger', version: '1.4.2', description: 'Logging library', dependencies: {}),
          Package.new(name: 'logger', version: '1.3.0', description: 'Logging library', dependencies: {})
        ],
        'database-orm' => [
          Package.new(name: 'database-orm', version: '5.0.1', description: 'Database ORM', dependencies: { 'query-builder' => '^2.0.0', 'connection-pool' => '^1.5.0' }),
          Package.new(name: 'database-orm', version: '4.9.0', description: 'Database ORM', dependencies: { 'query-builder' => '^1.8.0', 'connection-pool' => '^1.4.0' })
        ],
        'query-builder' => [
          Package.new(name: 'query-builder', version: '2.1.0', description: 'SQL query builder', dependencies: {}),
          Package.new(name: 'query-builder', version: '2.0.5', description: 'SQL query builder', dependencies: {}),
          Package.new(name: 'query-builder', version: '1.8.3', description: 'SQL query builder', dependencies: {})
        ],
        'connection-pool' => [
          Package.new(name: 'connection-pool', version: '1.5.2', description: 'Connection pooling', dependencies: {}),
          Package.new(name: 'connection-pool', version: '1.4.8', description: 'Connection pooling', dependencies: {})
        ],
        'uri-parser' => [
          Package.new(name: 'uri-parser', version: '1.2.0', description: 'URI parsing library', dependencies: {}),
          Package.new(name: 'uri-parser', version: '1.0.5', description: 'URI parsing library', dependencies: {})
        ],
        'web-framework' => [
          Package.new(name: 'web-framework', version: '4.5.0', description: 'Web application framework', dependencies: {
            'http-client' => '^2.0.0',
            'json-parser' => '^3.0.0',
            'logger' => '^1.3.0'
          }),
          Package.new(name: 'web-framework', version: '4.4.2', description: 'Web application framework', dependencies: {
            'http-client' => '^2.0.0',
            'json-parser' => '^3.0.0',
            'logger' => '^1.3.0'
          })
        ],
        'test-runner' => [
          Package.new(name: 'test-runner', version: '2.8.0', description: 'Testing framework', dependencies: { 'assertion-lib' => '^1.2.0' }),
          Package.new(name: 'test-runner', version: '2.7.5', description: 'Testing framework', dependencies: { 'assertion-lib' => '^1.1.0' })
        ],
        'assertion-lib' => [
          Package.new(name: 'assertion-lib', version: '1.2.3', description: 'Assertion library', dependencies: {}),
          Package.new(name: 'assertion-lib', version: '1.1.9', description: 'Assertion library', dependencies: {})
        ],
        'crypto-utils' => [
          Package.new(name: 'crypto-utils', version: '3.0.0', description: 'Cryptography utilities', dependencies: {}),
          Package.new(name: 'crypto-utils', version: '2.9.1', description: 'Cryptography utilities', dependencies: {})
        ],
        'validator' => [
          Package.new(name: 'validator', version: '2.3.1', description: 'Data validation library', dependencies: {}),
          Package.new(name: 'validator', version: '2.2.0', description: 'Data validation library', dependencies: {})
        ]
      }
    end
  end
end
