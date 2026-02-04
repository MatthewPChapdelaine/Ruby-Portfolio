module PkgMgr
  class Manifest
    MANIFEST_FILE = 'Pkgfile'

    attr_accessor :name, :version, :dependencies, :dev_dependencies, :description

    def initialize(name:, version: '0.1.0', dependencies: {}, dev_dependencies: {}, description: nil)
      @name = name
      @version = version
      @dependencies = dependencies
      @dev_dependencies = dev_dependencies
      @description = description
    end

    def self.load(file = MANIFEST_FILE)
      unless File.exist?(file)
        raise "#{file} not found. Run 'pkgmgr init' to create one."
      end

      data = parse_manifest(File.read(file))
      new(
        name: data[:name],
        version: data[:version],
        dependencies: data[:dependencies],
        dev_dependencies: data[:dev_dependencies],
        description: data[:description]
      )
    end

    def save(file = MANIFEST_FILE)
      content = generate_manifest
      File.write(file, content)
    end

    def add_dependency(name, version_constraint)
      @dependencies[name] = version_constraint
      @dev_dependencies.delete(name) # Remove from dev if exists
    end

    def add_dev_dependency(name, version_constraint)
      @dev_dependencies[name] = version_constraint
      @dependencies.delete(name) # Remove from prod if exists
    end

    def remove_dependency(name)
      @dependencies.delete(name) || @dev_dependencies.delete(name)
    end

    private

    def self.parse_manifest(content)
      data = {
        name: nil,
        version: '0.1.0',
        description: nil,
        dependencies: {},
        dev_dependencies: {}
      }

      current_section = nil

      content.each_line do |line|
        line = line.strip
        next if line.empty? || line.start_with?('#')

        case line
        when /^package\s+"([^"]+)"/
          data[:name] = $1
        when /^version\s+"([^"]+)"/
          data[:version] = $1
        when /^description\s+"([^"]+)"/
          data[:description] = $1
        when /^dependencies\s*\{/
          current_section = :dependencies
        when /^dev_dependencies\s*\{/
          current_section = :dev_dependencies
        when /^\}/
          current_section = nil
        when /^([a-zA-Z0-9_-]+)\s+"([^"]+)"/
          if current_section
            data[current_section][$1] = $2
          end
        end
      end

      data
    end

    def generate_manifest
      lines = []
      lines << "package \"#{@name}\""
      lines << "version \"#{@version}\""
      lines << "description \"#{@description}\"" if @description
      lines << ""

      if @dependencies.any?
        lines << "dependencies {"
        @dependencies.each do |name, version|
          lines << "  #{name} \"#{version}\""
        end
        lines << "}"
        lines << ""
      end

      if @dev_dependencies.any?
        lines << "dev_dependencies {"
        @dev_dependencies.each do |name, version|
          lines << "  #{name} \"#{version}\""
        end
        lines << "}"
        lines << ""
      end

      lines.join("\n")
    end
  end
end
