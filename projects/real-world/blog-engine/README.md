# Blog Engine

A full-featured, production-ready blogging platform built with Ruby and Sinatra.

## Features

- **User Authentication**: Secure BCrypt password hashing with session management
- **Blog Post Management**: Full CRUD operations with Markdown support via Redcarpet
- **Comments System**: User comments with admin approval workflow
- **Admin Panel**: Dashboard with statistics and content management
- **RESTful API**: JSON API for posts and comments (v1)
- **Database**: SQLite3 with ActiveRecord ORM
- **Security**: Session-based authentication, CSRF protection, input validation
- **Responsive Design**: Clean, modern CSS interface

## Installation

```bash
# Install dependencies
bundle install

# Initialize database and create admin user
ruby app.rb
```

Default admin credentials: `admin@example.com` / `admin123`

## Usage

### Development Server

```bash
# Run with auto-reload
bundle exec rerun ruby app.rb

# Or use rackup
bundle exec rackup -p 4567
```

Visit: `http://localhost:4567`

### Production Deployment

```bash
# Set session secret
export SESSION_SECRET="your-secure-random-secret"

# Run with Puma
bundle exec puma -p 4567
```

## API Endpoints

### Public API (v1)

```bash
# Get all posts
GET /api/v1/posts

# Get single post with comments
GET /api/v1/posts/:id
```

Example response:
```json
{
  "id": 1,
  "title": "Welcome Post",
  "content": "# Hello World...",
  "published_at": "2024-01-15T10:30:00Z",
  "author": "Admin User",
  "comments": [
    {
      "id": 1,
      "content": "Great post!",
      "author": "John Doe",
      "created_at": "2024-01-15T11:00:00Z"
    }
  ]
}
```

## Admin Features

Access admin panel at `/admin` (requires admin role)

- **Dashboard**: Overview statistics
- **Posts Management**: Create, edit, delete posts
- **Comments Moderation**: Approve or delete comments
- **Markdown Editor**: Write posts in Markdown

## Database Schema

### Users
- `id`, `name`, `email`, `password_digest`, `role`, `timestamps`

### Posts
- `id`, `user_id`, `title`, `content`, `published`, `published_at`, `timestamps`

### Comments
- `id`, `post_id`, `user_id`, `content`, `approved`, `timestamps`

## Security Features

- BCrypt password hashing
- Session-based authentication
- SQL injection protection (via ActiveRecord)
- XSS prevention (ERB auto-escaping, Redcarpet HTML filtering)
- CSRF token validation
- Input validation and sanitization

## Markdown Support

Supports full Markdown syntax:
- Headers, lists, links
- Code blocks with syntax highlighting
- Tables
- Blockquotes
- Emphasis (bold, italic)

## Project Structure

```
blog-engine/
├── app.rb              # Main application
├── config.ru           # Rack configuration
├── Gemfile            # Ruby dependencies
├── blog.db            # SQLite database
├── views/
│   ├── layouts/       # Layout templates
│   ├── posts/         # Post views
│   ├── admin/         # Admin panel views
│   ├── auth/          # Authentication views
│   └── errors/        # Error pages
└── public/
    └── css/           # Stylesheets
```

## Testing

```bash
# Test API endpoints
curl http://localhost:4567/api/v1/posts

# Create user via registration
curl -X POST http://localhost:4567/register \
  -d "name=Test User&email=test@example.com&password=secure123"
```

## Environment Variables

- `SESSION_SECRET`: Secret key for session encryption (required in production)

## License

MIT License - Production-ready code for educational and commercial use.
