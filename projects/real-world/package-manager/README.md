# Package Manager (PkgMgr)

A production-ready dependency management tool with semantic versioning, dependency resolution, and lock file generation.

## Features

- **Gemfile-like Manifest**: Human-readable `Pkgfile` format
- **Semantic Versioning**: Full semver support with `^`, `~`, `>=`, `<=`, `>`, `<` operators
- **Dependency Resolution**: Automatic version resolution with conflict detection
- **Lock File**: `Pkgfile.lock` ensures reproducible installs
- **Circular Dependency Detection**: Prevents infinite dependency loops
- **Dependency Tree Visualization**: ASCII tree view of dependencies
- **CLI Interface**: Powered by Thor with colorized output
- **Package Registry**: Simulated package repository with real versions

## Installation

```bash
# Install dependencies
bundle install

# Make CLI executable
chmod +x bin/pkgmgr

# Add to PATH or use ./bin/pkgmgr
```

## Usage

### Initialize Project

```bash
./bin/pkgmgr init --name=my-app --version=1.0.0
```

Creates `Pkgfile`:
```
package "my-app"
version "1.0.0"
```

### Add Dependencies

```bash
# Add production dependency
./bin/pkgmgr add web-framework "^4.5.0"

# Add dev dependency
./bin/pkgmgr add test-runner "^2.8.0" --dev
```

### Install All Dependencies

```bash
./bin/pkgmgr install
```

Resolves versions, generates `Pkgfile.lock`, installs to `packages/`

### Install Specific Package

```bash
./bin/pkgmgr install http-client
```

### Remove Package

```bash
./bin/pkgmgr remove web-framework
```

### List Packages

```bash
# Simple list
./bin/pkgmgr list

# Dependency tree
./bin/pkgmgr tree
```

Output:
```
Dependency tree:
└── web-framework@4.5.0
    ├── http-client@2.1.0
    │   └── uri-parser@1.2.0
    ├── json-parser@3.2.1
    └── logger@1.4.2
```

### Package Info

```bash
./bin/pkgmgr info database-orm
```

### Verify Integrity

```bash
./bin/pkgmgr verify
```

### Clean Install

```bash
./bin/pkgmgr clean
```

## Pkgfile Format

```
package "my-application"
version "1.0.0"
description "My awesome application"

dependencies {
  web-framework "^4.5.0"
  database-orm "^5.0.0"
  json-parser "~3.2.0"
}

dev_dependencies {
  test-runner "^2.8.0"
  assertion-lib "*"
}
```

## Semantic Versioning Operators

| Operator | Example | Meaning |
|----------|---------|---------|
| `^` | `^2.1.0` | Compatible with 2.x.x (2.1.0 <= version < 3.0.0) |
| `~` | `~2.1.0` | Approximately 2.1.x (2.1.0 <= version < 2.2.0) |
| `>=` | `>=2.0.0` | Greater than or equal to 2.0.0 |
| `<=` | `<=3.0.0` | Less than or equal to 3.0.0 |
| `>` | `>2.0.0` | Greater than 2.0.0 |
| `<` | `<3.0.0` | Less than 3.0.0 |
| exact | `2.1.0` | Exactly 2.1.0 |
| `*` | `*` | Any version |

## Lock File Format

`Pkgfile.lock` (JSON):
```json
{
  "version": "1.0",
  "generated": "2024-01-15T10:30:00Z",
  "packages": {
    "web-framework": "4.5.0",
    "http-client": "2.1.0",
    "uri-parser": "1.2.0",
    "json-parser": "3.2.1",
    "logger": "1.4.2"
  }
}
```

## Dependency Resolution

The resolver uses a recursive algorithm:

1. Parse all top-level dependencies from `Pkgfile`
2. For each dependency:
   - Find compatible versions from registry
   - Select highest compatible version
   - Recursively resolve transitive dependencies
3. Detect conflicts and circular dependencies
4. Generate lock file with resolved versions

### Conflict Detection

```ruby
dependencies {
  package-a "^1.0.0"  # requires shared-lib ^2.0.0
  package-b "^2.0.0"  # requires shared-lib ^1.5.0
}
```

If no version satisfies both constraints, resolver raises error.

### Circular Dependency Detection

```ruby
# package-a depends on package-b
# package-b depends on package-a
# Resolver detects: package-a -> package-b -> package-a
```

## Available Packages

The registry includes these packages:

- **web-framework** (4.5.0, 4.4.2) - Web application framework
- **database-orm** (5.0.1, 4.9.0) - Database ORM
- **http-client** (2.1.0, 2.0.5, 1.9.0) - HTTP client library
- **json-parser** (3.2.1, 3.1.0, 2.5.0) - Fast JSON parser
- **logger** (1.4.2, 1.3.0) - Logging library
- **query-builder** (2.1.0, 2.0.5, 1.8.3) - SQL query builder
- **connection-pool** (1.5.2, 1.4.8) - Connection pooling
- **uri-parser** (1.2.0, 1.0.5) - URI parsing
- **test-runner** (2.8.0, 2.7.5) - Testing framework
- **assertion-lib** (1.2.3, 1.1.9) - Assertion library
- **crypto-utils** (3.0.0, 2.9.1) - Cryptography
- **validator** (2.3.1, 2.2.0) - Data validation

## Project Structure

```
package-manager/
├── bin/
│   └── pkgmgr              # CLI entry point
├── lib/
│   ├── pkgmgr.rb           # Main module & CLI
│   └── pkgmgr/
│       ├── manifest.rb     # Pkgfile parser
│       ├── lockfile.rb     # Lock file manager
│       ├── package.rb      # Package model
│       ├── registry.rb     # Package registry
│       ├── resolver.rb     # Dependency resolver
│       └── installer.rb    # Package installer
├── Gemfile                 # Ruby dependencies
└── README.md
```

## Architecture

### Manifest
Parses `Pkgfile` format, manages dependencies.

### Lockfile
JSON-based lock file for reproducible installs.

### Registry
Simulates package repository with multiple versions.

### Resolver
Core dependency resolution algorithm with conflict detection.

### Installer
Installs packages to `packages/` directory with metadata.

## Example Workflow

```bash
# 1. Initialize
./bin/pkgmgr init --name=blog-app

# 2. Add dependencies
./bin/pkgmgr add web-framework "^4.5.0"
./bin/pkgmgr add database-orm "^5.0.0"
./bin/pkgmgr add json-parser "~3.2.0"

# 3. Add dev dependencies
./bin/pkgmgr add test-runner "^2.8.0" --dev

# 4. Install
./bin/pkgmgr install

# Output:
# Installing dependencies...
#   Installing web-framework@4.5.0...
#   Installing http-client@2.1.0...
#   Installing uri-parser@1.2.0...
#   Installing json-parser@3.2.1...
#   Installing logger@1.4.2...
#   Installing database-orm@5.0.1...
#   Installing query-builder@2.1.0...
#   Installing connection-pool@1.5.2...
#   Installing test-runner@2.8.0...
#   Installing assertion-lib@1.2.3...
# ✓ Installed 10 packages

# 5. View tree
./bin/pkgmgr tree

# 6. Verify
./bin/pkgmgr verify
# Lockfile is valid
```

## Advanced Features

### Custom Registry

Extend `Registry` class to fetch from real package sources:

```ruby
def find_package(name, version = nil)
  # Fetch from npm, RubyGems, etc.
  response = HTTP.get("https://registry.example.com/#{name}")
  # Parse and return Package object
end
```

### Caching

Add caching layer in `Installer`:

```ruby
def download_package(name, version)
  cache_dir = File.expand_path('~/.pkgmgr/cache')
  # Check cache before downloading
end
```

### Authentication

Add auth to registry requests:

```ruby
def authenticate
  token = ENV['PKGMGR_TOKEN']
  # Add to request headers
end
```

## Testing

```bash
# Create test project
mkdir test-app && cd test-app

# Initialize and add packages
../bin/pkgmgr init --name=test-app
../bin/pkgmgr add web-framework "^4.5.0"
../bin/pkgmgr install

# Verify installation
ls packages/
../bin/pkgmgr list
../bin/pkgmgr tree
```

## Environment Variables

- `DEBUG=1` - Enable debug output for error traces

## License

MIT License - Production-ready for educational and commercial use.
