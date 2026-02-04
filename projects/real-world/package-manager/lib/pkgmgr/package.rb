module PkgMgr
  class Package
    attr_reader :name, :version, :description, :dependencies

    def initialize(name:, version:, description: nil, dependencies: {})
      @name = name
      @version = version
      @description = description
      @dependencies = dependencies
    end

    def to_s
      "#{@name}@#{@version}"
    end

    def semantic_version
      Semantic::Version.new(@version)
    end
  end
end
