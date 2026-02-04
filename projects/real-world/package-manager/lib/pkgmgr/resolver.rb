module PkgMgr
  class Resolver
    def initialize(dependencies)
      @dependencies = dependencies
      @registry = Registry.new
      @resolved = {}
    end

    def resolve
      @dependencies.each do |name, constraint|
        resolve_package(name, constraint)
      end
      @resolved
    end

    def self.satisfies?(version, constraint)
      sem_version = Semantic::Version.new(version)
      
      case constraint
      when /^\^(\d+\.\d+\.\d+)$/
        base = Semantic::Version.new($1)
        sem_version >= base && sem_version.major == base.major
      when /^~(\d+\.\d+\.\d+)$/
        base = Semantic::Version.new($1)
        sem_version >= base && sem_version.major == base.major && sem_version.minor == base.minor
      when /^>=(\d+\.\d+\.\d+)$/
        base = Semantic::Version.new($1)
        sem_version >= base
      when /^<=(\d+\.\d+\.\d+)$/
        base = Semantic::Version.new($1)
        sem_version <= base
      when /^>(\d+\.\d+\.\d+)$/
        base = Semantic::Version.new($1)
        sem_version > base
      when /^<(\d+\.\d+\.\d+)$/
        base = Semantic::Version.new($1)
        sem_version < base
      when /^(\d+\.\d+\.\d+)$/
        sem_version == Semantic::Version.new($1)
      when '*'
        true
      else
        false
      end
    rescue
      false
    end

    private

    def resolve_package(name, constraint, chain = [])
      if chain.include?(name)
        raise "Circular dependency detected: #{chain.join(' -> ')} -> #{name}"
      end

      if @resolved[name]
        unless self.class.satisfies?(@resolved[name], constraint)
          raise "Version conflict for #{name}: need #{constraint}, have #{@resolved[name]}"
        end
        return
      end

      available = @registry.available_versions(name, constraint)
      
      if available.empty?
        raise "No version of #{name} satisfies #{constraint}"
      end

      package = available.max_by { |p| Semantic::Version.new(p.version) }
      @resolved[name] = package.version

      package.dependencies.each do |dep_name, dep_constraint|
        resolve_package(dep_name, dep_constraint, chain + [name])
      end
    end
  end
end
