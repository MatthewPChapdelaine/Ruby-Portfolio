require 'thor'
require 'json'
require 'colorize'
require 'semantic'

require_relative 'pkgmgr/manifest'
require_relative 'pkgmgr/lockfile'
require_relative 'pkgmgr/resolver'
require_relative 'pkgmgr/package'
require_relative 'pkgmgr/registry'
require_relative 'pkgmgr/installer'

module PkgMgr
  class CLI < Thor
    def self.exit_on_failure?
      true
    end

    desc "install [PACKAGE]", "Install all dependencies or a specific package"
    option :save, type: :boolean, default: true, desc: "Save to manifest"
    option :dev, type: :boolean, default: false, desc: "Install as dev dependency"
    def install(package_name = nil)
      if package_name
        install_package(package_name, options)
      else
        install_all
      end
    end

    desc "add PACKAGE VERSION", "Add a new dependency"
    option :dev, type: :boolean, default: false, desc: "Add as dev dependency"
    def add(package_name, version_constraint)
      manifest = Manifest.load
      
      if options[:dev]
        manifest.add_dev_dependency(package_name, version_constraint)
      else
        manifest.add_dependency(package_name, version_constraint)
      end
      
      manifest.save
      puts "Added #{package_name} #{version_constraint}".colorize(:green)
      
      invoke :install
    end

    desc "remove PACKAGE", "Remove a dependency"
    def remove(package_name)
      manifest = Manifest.load
      
      if manifest.remove_dependency(package_name)
        manifest.save
        puts "Removed #{package_name}".colorize(:green)
        
        lockfile = Lockfile.load
        lockfile.remove_package(package_name)
        lockfile.save
        
        puts "Run 'pkgmgr install' to update dependencies".colorize(:yellow)
      else
        puts "Package #{package_name} not found in manifest".colorize(:red)
        exit 1
      end
    end

    desc "list", "List all installed packages"
    option :tree, type: :boolean, default: false, desc: "Show dependency tree"
    def list
      lockfile = Lockfile.load
      
      if lockfile.packages.empty?
        puts "No packages installed".colorize(:yellow)
        return
      end

      if options[:tree]
        display_tree(lockfile)
      else
        display_list(lockfile)
      end
    end

    desc "tree", "Display dependency tree"
    def tree
      invoke :list, [], tree: true
    end

    desc "init", "Initialize a new package manifest"
    option :name, type: :string, desc: "Package name"
    option :version, type: :string, default: "0.1.0", desc: "Initial version"
    def init
      if File.exist?('Pkgfile')
        puts "Pkgfile already exists".colorize(:yellow)
        return
      end

      name = options[:name] || File.basename(Dir.pwd)
      
      manifest = Manifest.new(
        name: name,
        version: options[:version],
        dependencies: {},
        dev_dependencies: {}
      )
      
      manifest.save
      puts "Created Pkgfile for #{name}".colorize(:green)
    end

    desc "info PACKAGE", "Show package information"
    def info(package_name)
      registry = Registry.new
      package = registry.find_package(package_name)
      
      if package
        puts "Package: #{package.name}".colorize(:cyan)
        puts "Version: #{package.version}"
        puts "Description: #{package.description}"
        puts "\nDependencies:".colorize(:yellow)
        if package.dependencies.any?
          package.dependencies.each do |name, version|
            puts "  #{name} #{version}"
          end
        else
          puts "  None"
        end
      else
        puts "Package #{package_name} not found".colorize(:red)
        exit 1
      end
    end

    desc "verify", "Verify lockfile matches manifest"
    def verify
      manifest = Manifest.load
      lockfile = Lockfile.load
      
      errors = []
      
      manifest.dependencies.each do |name, constraint|
        locked_version = lockfile.get_version(name)
        if locked_version.nil?
          errors << "#{name} is in manifest but not in lockfile"
        elsif !Resolver.satisfies?(locked_version, constraint)
          errors << "#{name}@#{locked_version} doesn't satisfy #{constraint}"
        end
      end
      
      if errors.any?
        puts "Verification failed:".colorize(:red)
        errors.each { |e| puts "  - #{e}" }
        exit 1
      else
        puts "Lockfile is valid".colorize(:green)
      end
    end

    desc "clean", "Remove all installed packages"
    def clean
      if File.exist?('packages/')
        FileUtils.rm_rf('packages/')
        puts "Removed packages directory".colorize(:green)
      end
      
      if File.exist?('Pkgfile.lock')
        File.delete('Pkgfile.lock')
        puts "Removed lockfile".colorize(:green)
      end
    end

    desc "version", "Show version"
    def version
      puts "PkgMgr version 1.0.0"
    end

    private

    def install_all
      puts "Installing dependencies...".colorize(:cyan)
      
      manifest = Manifest.load
      all_deps = manifest.dependencies.merge(manifest.dev_dependencies)
      
      if all_deps.empty?
        puts "No dependencies to install".colorize(:yellow)
        return
      end

      resolver = Resolver.new(all_deps)
      resolved = resolver.resolve
      
      lockfile = Lockfile.new(resolved)
      lockfile.save
      
      installer = Installer.new(resolved)
      installer.install_all
      
      puts "\n✓ Installed #{resolved.size} packages".colorize(:green)
    end

    def install_package(package_name, options)
      puts "Installing #{package_name}...".colorize(:cyan)
      
      manifest = Manifest.load
      registry = Registry.new
      
      package = registry.find_package(package_name)
      unless package
        puts "Package #{package_name} not found".colorize(:red)
        exit 1
      end

      if options[:save]
        version_constraint = "^#{package.version}"
        if options[:dev]
          manifest.add_dev_dependency(package_name, version_constraint)
        else
          manifest.add_dependency(package_name, version_constraint)
        end
        manifest.save
      end

      invoke :install
    end

    def display_list(lockfile)
      puts "Installed packages:".colorize(:cyan)
      lockfile.packages.each do |name, version|
        puts "  #{name}@#{version}".colorize(:green)
      end
    end

    def display_tree(lockfile)
      manifest = Manifest.load
      registry = Registry.new
      
      puts "Dependency tree:".colorize(:cyan)
      
      manifest.dependencies.each do |name, _|
        print_tree(name, lockfile, registry, "", true)
      end
      
      if manifest.dev_dependencies.any?
        puts "\nDev dependencies:".colorize(:yellow)
        manifest.dev_dependencies.each do |name, _|
          print_tree(name, lockfile, registry, "", true)
        end
      end
    end

    def print_tree(package_name, lockfile, registry, prefix, is_last)
      version = lockfile.get_version(package_name)
      connector = is_last ? "└── " : "├── "
      
      puts "#{prefix}#{connector}#{package_name}@#{version}".colorize(:green)
      
      package = registry.find_package(package_name, version)
      return unless package && package.dependencies.any?
      
      new_prefix = prefix + (is_last ? "    " : "│   ")
      deps = package.dependencies.keys
      
      deps.each_with_index do |dep_name, index|
        print_tree(dep_name, lockfile, registry, new_prefix, index == deps.size - 1)
      end
    end
  end
end
