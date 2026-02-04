require 'sinatra/base'
require 'sinatra/json'
require 'active_record'
require 'bcrypt'
require 'redcarpet'

class BlogEngine < Sinatra::Base
  configure do
    enable :sessions
    set :session_secret, ENV.fetch('SESSION_SECRET', 'development_secret_key_change_in_production')
    set :views, File.expand_path('views', __dir__)
    set :public_folder, File.expand_path('public', __dir__)
    
    ActiveRecord::Base.establish_connection(
      adapter: 'sqlite3',
      database: 'blog.db'
    )
  end

  helpers do
    def authenticated?
      !session[:user_id].nil?
    end

    def current_user
      @current_user ||= User.find_by(id: session[:user_id]) if authenticated?
    end

    def admin?
      authenticated? && current_user&.admin?
    end

    def require_auth
      redirect '/login' unless authenticated?
    end

    def require_admin
      halt 403, erb(:'errors/forbidden') unless admin?
    end

    def markdown(text)
      return '' unless text
      renderer = Redcarpet::Render::HTML.new(hard_wrap: true, filter_html: true)
      markdown = Redcarpet::Markdown.new(renderer, autolink: true, tables: true, fenced_code_blocks: true)
      markdown.render(text)
    end

    def truncate(text, length = 200)
      return '' unless text
      text.length > length ? text[0...length] + '...' : text
    end
  end

  before do
    @current_user = current_user if authenticated?
  end

  get '/' do
    @posts = Post.published.order(published_at: :desc).limit(10)
    erb :'posts/index'
  end

  get '/posts/:id' do
    @post = Post.published.find_by(id: params[:id])
    halt 404, erb(:'errors/not_found') unless @post
    @comments = @post.comments.approved.order(created_at: :desc)
    erb :'posts/show'
  end

  get '/login' do
    redirect '/' if authenticated?
    erb :'auth/login'
  end

  post '/login' do
    user = User.find_by(email: params[:email])
    if user&.authenticate(params[:password])
      session[:user_id] = user.id
      redirect params[:redirect_to] || '/'
    else
      @error = 'Invalid email or password'
      erb :'auth/login'
    end
  end

  post '/logout' do
    session.clear
    redirect '/'
  end

  get '/register' do
    redirect '/' if authenticated?
    erb :'auth/register'
  end

  post '/register' do
    user = User.new(
      name: params[:name],
      email: params[:email],
      password: params[:password]
    )
    if user.save
      session[:user_id] = user.id
      redirect '/'
    else
      @error = user.errors.full_messages.join(', ')
      erb :'auth/register'
    end
  end

  post '/posts/:id/comments' do
    require_auth
    @post = Post.published.find_by(id: params[:id])
    halt 404 unless @post
    
    comment = @post.comments.build(
      user: current_user,
      content: params[:content],
      approved: admin?
    )
    
    if comment.save
      redirect "/posts/#{@post.id}#comment-#{comment.id}"
    else
      @error = comment.errors.full_messages.join(', ')
      @comments = @post.comments.approved.order(created_at: :desc)
      erb :'posts/show'
    end
  end

  namespace '/admin' do
    before do
      require_auth
      require_admin
    end

    get '' do
      @posts_count = Post.count
      @comments_count = Comment.count
      @pending_comments = Comment.pending.count
      @users_count = User.count
      erb :'admin/dashboard'
    end

    get '/posts' do
      @posts = Post.order(created_at: :desc)
      erb :'admin/posts/index'
    end

    get '/posts/new' do
      @post = Post.new
      erb :'admin/posts/form'
    end

    post '/posts' do
      @post = Post.new(
        user: current_user,
        title: params[:title],
        content: params[:content],
        published: params[:published] == 'true'
      )
      @post.published_at = Time.now if @post.published?
      
      if @post.save
        redirect '/admin/posts'
      else
        @error = @post.errors.full_messages.join(', ')
        erb :'admin/posts/form'
      end
    end

    get '/posts/:id/edit' do
      @post = Post.find_by(id: params[:id])
      halt 404 unless @post
      erb :'admin/posts/form'
    end

    put '/posts/:id' do
      @post = Post.find_by(id: params[:id])
      halt 404 unless @post
      
      was_published = @post.published?
      @post.assign_attributes(
        title: params[:title],
        content: params[:content],
        published: params[:published] == 'true'
      )
      @post.published_at = Time.now if @post.published? && !was_published
      
      if @post.save
        redirect '/admin/posts'
      else
        @error = @post.errors.full_messages.join(', ')
        erb :'admin/posts/form'
      end
    end

    delete '/posts/:id' do
      post = Post.find_by(id: params[:id])
      post&.destroy
      redirect '/admin/posts'
    end

    get '/comments' do
      @comments = Comment.includes(:post, :user).order(created_at: :desc)
      erb :'admin/comments/index'
    end

    post '/comments/:id/approve' do
      comment = Comment.find_by(id: params[:id])
      comment&.update(approved: true)
      redirect back
    end

    delete '/comments/:id' do
      comment = Comment.find_by(id: params[:id])
      comment&.destroy
      redirect '/admin/comments'
    end
  end

  namespace '/api/v1' do
    before do
      content_type :json
    end

    get '/posts' do
      posts = Post.published.order(published_at: :desc).limit(20)
      json posts.map { |p| {
        id: p.id,
        title: p.title,
        content: p.content,
        published_at: p.published_at,
        author: p.user.name
      }}
    end

    get '/posts/:id' do
      post = Post.published.find_by(id: params[:id])
      halt 404, json(error: 'Not found') unless post
      
      json(
        id: post.id,
        title: post.title,
        content: post.content,
        published_at: post.published_at,
        author: post.user.name,
        comments: post.comments.approved.map { |c| {
          id: c.id,
          content: c.content,
          author: c.user.name,
          created_at: c.created_at
        }}
      )
    end
  end

  error 404 do
    erb :'errors/not_found'
  end

  error 403 do
    erb :'errors/forbidden'
  end

  error 500 do
    erb :'errors/error'
  end
end

class User < ActiveRecord::Base
  has_secure_password
  
  has_many :posts
  has_many :comments

  validates :name, presence: true, length: { minimum: 2 }
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 6 }, if: :password_digest_changed?

  def admin?
    role == 'admin'
  end
end

class Post < ActiveRecord::Base
  belongs_to :user
  has_many :comments, dependent: :destroy

  validates :title, presence: true, length: { minimum: 3 }
  validates :content, presence: true, length: { minimum: 10 }
  validates :user, presence: true

  scope :published, -> { where(published: true) }
  scope :draft, -> { where(published: false) }
end

class Comment < ActiveRecord::Base
  belongs_to :post
  belongs_to :user

  validates :content, presence: true, length: { minimum: 1, maximum: 1000 }
  validates :post, presence: true
  validates :user, presence: true

  scope :approved, -> { where(approved: true) }
  scope :pending, -> { where(approved: false) }
end

if __FILE__ == $0
  unless File.exist?('blog.db')
    ActiveRecord::Schema.define do
      create_table :users do |t|
        t.string :name, null: false
        t.string :email, null: false, index: { unique: true }
        t.string :password_digest, null: false
        t.string :role, default: 'user'
        t.timestamps
      end

      create_table :posts do |t|
        t.references :user, null: false, foreign_key: true
        t.string :title, null: false
        t.text :content, null: false
        t.boolean :published, default: false
        t.datetime :published_at
        t.timestamps
      end

      create_table :comments do |t|
        t.references :post, null: false, foreign_key: true
        t.references :user, null: false, foreign_key: true
        t.text :content, null: false
        t.boolean :approved, default: false
        t.timestamps
      end
    end

    admin = User.create!(
      name: 'Admin User',
      email: 'admin@example.com',
      password: 'admin123',
      role: 'admin'
    )

    post = Post.create!(
      user: admin,
      title: 'Welcome to Blog Engine',
      content: "# Hello World\n\nThis is your first blog post. You can write posts using **Markdown**!\n\n## Features\n\n- User authentication\n- Blog post management\n- Comments system\n- Admin panel\n- RESTful API",
      published: true,
      published_at: Time.now
    )

    puts "Database initialized!"
    puts "Admin credentials: admin@example.com / admin123"
  end

  BlogEngine.run!
end
