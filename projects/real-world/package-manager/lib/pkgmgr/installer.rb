require 'fileutils'

module PkgMgr
  class Installer
    PACKAGES_DIR = 'packages'

    def initialize(resolved_packages)
      @resolved = resolved_packages
      @registry = Registry.new
    end

    def install_all
      FileUtils.mkdir_p(PACKAGES_DIR)
      
      @resolved.each do |name, version|
        install_package(name, version)
      end
    end

    private

    def install_package(name, version)
      package = @registry.find_package(name, version)
      raise "Package #{name}@#{version} not found" unless package

      pkg_dir = File.join(PACKAGES_DIR, name, version)
      
      if Dir.exist?(pkg_dir)
        puts "  #{name}@#{version} already installed".colorize(:light_black)
        return
      end

      puts "  Installing #{name}@#{version}...".colorize(:light_blue)
      
      FileUtils.mkdir_p(pkg_dir)
      
      package_json = {
        name: package.name,
        version: package.version,
        description: package.description,
        dependencies: package.dependencies
      }
      
      File.write(File.join(pkg_dir, 'package.json'), JSON.pretty_generate(package_json))
      
      readme = <<~README
        # #{package.name}
        
        Version: #{package.version}
        
        #{package.description}
        
        ## Dependencies
        
        #{package.dependencies.any? ? package.dependencies.map { |n, v| "- #{n} #{v}" }.join("\n") : "None"}
        
        ---
        Installed by PkgMgr
      README
      
      File.write(File.join(pkg_dir, 'README.md'), readme)
      
      lib_dir = File.join(pkg_dir, 'lib')
      FileUtils.mkdir_p(lib_dir)
      
      File.write(File.join(lib_dir, "#{package.name.gsub('-', '_')}.rb"), <<~RUBY)
        # #{package.name} v#{package.version}
        # #{package.description}
        
        module #{package.name.split('-').map(&:capitalize).join}
          VERSION = "#{package.version}"
          
          def self.info
            {
              name: "#{package.name}",
              version: VERSION,
              description: "#{package.description}"
            }
          end
        end
      RUBY
    end
  end
end
