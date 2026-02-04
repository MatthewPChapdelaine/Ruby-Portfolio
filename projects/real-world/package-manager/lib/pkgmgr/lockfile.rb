require 'json'

module PkgMgr
  class Lockfile
    LOCKFILE = 'Pkgfile.lock'

    attr_reader :packages

    def initialize(packages = {})
      @packages = packages
    end

    def self.load(file = LOCKFILE)
      if File.exist?(file)
        data = JSON.parse(File.read(file))
        new(data['packages'] || {})
      else
        new
      end
    end

    def save(file = LOCKFILE)
      data = {
        'version' => '1.0',
        'generated' => Time.now.utc.iso8601,
        'packages' => @packages
      }
      File.write(file, JSON.pretty_generate(data))
    end

    def get_version(package_name)
      @packages[package_name]
    end

    def add_package(name, version)
      @packages[name] = version
    end

    def remove_package(name)
      @packages.delete(name)
    end

    def empty?
      @packages.empty?
    end
  end
end
