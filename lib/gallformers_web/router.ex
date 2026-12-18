defmodule GallformersWeb.Router do
  use GallformersWeb, :router

  alias GallformersWeb.Plugs.ContentSecurityPolicy
  alias GallformersWeb.Plugs.FetchCurrentUser

  # The Content-Security-Policy, enforced on every page, with violations
  # reported to /csp-reports. A literal string, because that is the only
  # form Sobelow's Config.CSP check reads. The images CDN is
  # config :gallformers, :images, cdn_url; the script hash is the root
  # layout's theme-init script; LiveDashboard's fonts are data: URLs;
  # frame-src is for dev's live-reload frame.
  # Violations go to CspReportController by report-uri, not report-to: tried
  # locally, Chrome sent no report-to reports, and it ignores report-uri when
  # both are set. The third-party pages add a nonce (ContentSecurityPolicy).
  @secure_browser_headers %{
    "content-security-policy" =>
      "default-src 'none'; script-src 'self' 'sha256-x7amPhVFARqXtxmncCZuyvXRxAV3Vt8g/jX7jOX6bj8='; style-src 'self' 'unsafe-inline'; img-src 'self' https://dhz6u1p7t6okk.cloudfront.net https://inaturalist-open-data.s3.amazonaws.com https://static.inaturalist.org https://s.gravatar.com https://cdn.auth0.com data: blob:; font-src 'self' data:; connect-src 'self' https://*.s3.amazonaws.com; frame-src 'self'; form-action 'self'; frame-ancestors 'none'; manifest-src 'self'; base-uri 'self'; object-src 'none'; report-uri /csp-reports"
  }

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {GallformersWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers, @secure_browser_headers
    plug GallformersWeb.Plugs.BrowserSupportBanner
    plug :fetch_current_user
    plug GallformersWeb.Plugs.Analytics
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug GallformersWeb.Plugs.CORS
    plug GallformersWeb.Plugs.ApiCache
    plug OpenApiSpex.Plug.PutApiSpec, module: GallformersWeb.ApiSpec
  end

  # Old /gall/:id, /host/:id and /species/:id URLs of records that became no
  # page (301).
  pipeline :legacy_entity_redirects do
    plug GallformersWeb.Plugs.LegacyEntityRedirect
  end

  pipeline :admin do
    plug GallformersWeb.Plugs.RequireAdmin
    plug GallformersWeb.Plugs.EnforceReadOnly
  end

  pipeline :superadmin do
    plug GallformersWeb.Plugs.RequireSuperAdmin
    plug GallformersWeb.Plugs.EnforceReadOnly
  end

  pipeline :operator do
    plug GallformersWeb.Plugs.RequireOperator
  end

  # The third-party pages whose inline scripts need a nonce
  pipeline :csp_nonce do
    plug ContentSecurityPolicy
  end

  # Swagger UI also loads its bundle and stylesheet from cdnjs
  pipeline :swagger_ui_csp do
    plug ContentSecurityPolicy, sources: ["https://cdnjs.cloudflare.com"]
  end

  defp fetch_current_user(conn, _opts) do
    FetchCurrentUser.call(conn, [])
  end

  # Health check for Fly.io (no pipeline needed)
  get "/health", GallformersWeb.HealthController, :check

  # Browsers' reports of what the Content-Security-Policy blocked
  post "/csp-reports", GallformersWeb.CspReportController, :create

  # Public routes
  scope "/", GallformersWeb do
    get "/sitemap.xml", SitemapController, :index
    get "/robots.txt", RobotsController, :index
  end

  # Legacy URL redirects (301)
  scope "/", GallformersWeb do
    pipe_through :browser

    get "/refindex", RedirectController, :articles
    get "/ref/:slug", RedirectController, :article
    get "/explore", RedirectController, :explore
    get "/taxonomy/:id", RedirectController, :taxonomy
  end

  # Auth routes (login/logout via Auth0)
  scope "/auth", GallformersWeb do
    pipe_through :browser

    get "/logout", AuthController, :logout
    get "/:provider", AuthController, :request
    get "/:provider/callback", AuthController, :callback
  end

  # Admin routes (require authentication)
  scope "/admin", GallformersWeb do
    pipe_through [:browser, :admin]

    get "/refresh-session", AuthController, :refresh_session

    live "/", Admin.DashboardLive

    # Glossary admin
    live "/glossary", Admin.GlossaryLive.Index, :index
    live "/glossary/new", Admin.GlossaryLive.Form, :new
    live "/glossary/:id", Admin.GlossaryLive.Form, :edit

    # Articles admin
    live "/articles", Admin.ArticleLive.Index, :index
    live "/articles/new", Admin.ArticleLive.Form, :new
    live "/articles/:id", Admin.ArticleLive.Form, :edit

    # Keys admin
    live "/keys", Admin.KeyLive.Index, :index
    live "/keys/new", Admin.KeyLive.Form, :new
    live "/keys/:id", Admin.KeyLive.Form, :edit

    # User profile
    live "/profile", Admin.ProfileLive

    # The deleted old-domain screens' URLs (301) where a new screen replaces
    # them (matter a856); other old admin URLs are not found.
    get "/hosts", AdminRedirectController, :taxonomy
    get "/hosts/new", AdminRedirectController, :new_taxon
    get "/hosts/:id", AdminRedirectController, :host
    get "/section", AdminRedirectController, :taxonomy
    get "/section/*path", AdminRedirectController, :taxonomy
    get "/species-sources/*path", AdminRedirectController, :sources
    get "/gallhost", AdminRedirectController, :gall_host
    get "/galls", AdminRedirectController, :galls
    get "/galls/:id", AdminRedirectController, :gall
    get "/images", AdminRedirectController, :images
    # The item-first review queue, replaced by the Source-down review (6611)
    get "/queue", AdminRedirectController, :queue
    get "/queue/packages/:id", AdminRedirectController, :queue_package
    # The vocabulary requests, replaced by the vocabulary page (d213)
    get "/vocab-requests", AdminRedirectController, :vocab_requests
  end

  # The admin screens on the new back-end (matter a856). Their own live
  # session's on_mount hook requires an admin on every mount and resolves the
  # signed-in user to the `Gallformers.Audit.Actor` their writes name.
  scope "/admin", GallformersWeb do
    pipe_through [:browser, :admin]

    live_session :admin, on_mount: {GallformersWeb.Live.UserAuth, :require_admin_actor} do
      # Source-down review of import packages, and Gall rename proposals (6611)
      live "/review", Admin.ReviewLive.Sources, :index
      live "/review/renames", Admin.ReviewLive.Renames, :index
      live "/review/merges", Admin.ReviewLive.Merges, :index
      # The taxonomy queue: Sources' taxonomic statements to accept (f923)
      live "/review/taxonomy", Admin.ReviewLive.Taxonomy, :index
      live "/changes", Admin.ChangesLive, :index
      live "/observation", Admin.ObservationLive, :index
      # One Source's review, one thing at a time (6611); the Gallformers notes apart
      live "/review/notes", Admin.ReviewLive.Source, :index
      live "/review/sources/:id", Admin.ReviewLive.Review, :source
      live "/review/packages/:package_id", Admin.ReviewLive.Review, :package
      # A Source's Facts: what approving writes, with edits (f14c, item 4)
      live "/review/sources/:id/facts", Admin.ReviewLive.Facts, :source
      live "/review/packages/:package_id/facts", Admin.ReviewLive.Facts, :package
      # A Source's review steps: names, galls, disputes, traits, hedges (d213)
      live "/review/sources/:id/:step", Admin.ReviewLive.Step, :source
      live "/review/packages/:package_id/:step", Admin.ReviewLive.Step, :package

      # Source editor
      live "/sources", Admin.SourceLive.Index, :index
      live "/sources/:id", Admin.SourceLive.Edit, :edit

      # Gall page

      # Taxonomy admin (plants and their Host ranges included)
      live "/taxonomy", Admin.TaxonomyLive.Index, :index
      live "/taxonomy/new", Admin.TaxonomyLive.New, :new
      live "/taxonomy/:id", Admin.TaxonomyLive.Edit, :edit

      # Host range review (WCVP); "match all filtered" is superadmin-only
      live "/host-range", Admin.HostRangeLive
    end
  end

  # Super admin routes (require superadmin role).
  #
  # Plugs don't run on live navigation, so the role-restricted screens get
  # live sessions of their own: navigating into them from another admin
  # screen reloads over HTTP, through the plugs, and the on_mount hook checks
  # the role whenever one of them mounts.
  scope "/admin", GallformersWeb do
    pipe_through [:browser, :superadmin]

    live_session :superadmin, on_mount: {GallformersWeb.Live.UserAuth, :require_superadmin} do
      # User management (superadmin only)
      live "/users", Admin.UsersLive, :index
      # The Trait vocabulary: Source terms and categories (d213)
      live "/vocabulary", Admin.VocabularyLive, :index
    end
  end

  # Operator routes (require operator role), in their own live session like
  # the superadmin routes above.
  scope "/admin", GallformersWeb do
    pipe_through [:browser, :operator]

    live_session :operator, on_mount: {GallformersWeb.Live.UserAuth, :require_operator} do
      live "/ops", Admin.OpsLive, :index
    end
  end

  # Public routes
  scope "/", GallformersWeb do
    pipe_through [:browser, :legacy_entity_redirects]

    # Controller-rendered pages (no WebSocket needed)
    get "/about", AboutController, :show
    get "/articles", ArticlesController, :index
    get "/articles/:slug", ArticleController, :show
    get "/privacy", PrivacyController, :show
    get "/filterguide", FilterGuideController, :show

    live_session :public,
      on_mount: [
        {GallformersWeb.Live.UserAuth, :fetch_current_user},
        {GallformersWeb.Live.UserAuth, :fetch_curator},
        {GallformersWeb.Live.ContinentScope, :default},
        {GallformersWeb.Analytics.TrackPageView, :default}
      ] do
      # Home
      live "/", HomeLive

      # Content pages
      live "/analytics", AnalyticsLive
      live "/glossary", GlossaryLive
      live "/globalsearch", SearchLive
      live "/galls", GallsBrowseLive
      live "/hosts", HostsBrowseLive
      live "/places", PlacesBrowseLive

      # ID Tool
      live "/id", IDLive

      # Identification Keys
      live "/keys", KeysLive
      live "/keys/:slug", KeyLive

      # Entity pages
      live "/gall/:id", GallLive
      live "/host/:id", HostLive
      live "/species/:id", SpeciesLive
      live "/family/:name", IntermediateLive, :family
      live "/genus/:name", GenusLive
      live "/source/:id", SourceLive
      live "/section/:name", SectionLive
      live "/place/:code", PlaceLive

      # Intermediate rank-typed routes (all point to IntermediateLive)
      live "/subfamily/:name", IntermediateLive, :subfamily
      live "/tribe/:name", IntermediateLive, :tribe
      live "/subtribe/:name", IntermediateLive, :subtribe
      live "/infratribe/:name", IntermediateLive, :infratribe
      live "/supertribe/:name", IntermediateLive, :supertribe
      live "/infrafamily/:name", IntermediateLive, :infrafamily

      # User profiles
      live "/user/:nickname", UserProfileLive
    end
  end

  # API documentation routes
  scope "/api" do
    pipe_through :api
    get "/docs/openapi.json", OpenApiSpex.Plug.RenderSpec, spec: GallformersWeb.ApiSpec
  end

  scope "/api/docs" do
    pipe_through [:browser, :swagger_ui_csp]

    get "/", OpenApiSpex.Plug.SwaggerUI,
      path: "/api/docs/openapi.json",
      csp_nonce_assign_key: %{script: :csp_nonce}
  end

  # API v2 routes
  scope "/api/v2", GallformersWeb.API do
    pipe_through [:api, GallformersWeb.Plugs.RateLimiter]

    # Gall endpoints
    get "/galls", GallController, :index
    get "/galls/:id", GallController, :show
    get "/galls/:id/images", GallController, :images
    get "/galls/:id/sources", GallController, :sources

    # Host endpoints
    get "/hosts", HostController, :index
    get "/hosts/:id", HostController, :show
    get "/hosts/:id/images", HostController, :images
    get "/hosts/:id/galls", HostController, :galls

    # Taxonomy endpoints
    get "/genera", TaxonomyController, :genera
    get "/families", TaxonomyController, :families
    get "/families/:id", TaxonomyController, :family
    get "/genera/:id", TaxonomyController, :genus
    get "/sections", TaxonomyController, :sections
    get "/sections/:id", TaxonomyController, :section
    get "/intermediates/:id", TaxonomyController, :intermediate

    # Source endpoints
    get "/sources", SourceController, :index
    get "/sources/:id", SourceController, :show

    # Glossary endpoints
    get "/glossary", GlossaryController, :index
    get "/glossary/by-word/:word", GlossaryController, :by_word

    # Place endpoints
    get "/places", PlaceController, :index

    # Search
    get "/search", SearchController, :search

    # Stats
    get "/stats", StatsController, :index
  end

  # LiveDashboard — superadmin only in all environments
  import Oban.Web.Router
  import Phoenix.LiveDashboard.Router

  scope "/admin" do
    pipe_through [:browser, :superadmin, :csp_nonce]

    oban_dashboard("/jobs", csp_nonce_assign_key: :csp_nonce)
  end

  scope "/admin" do
    pipe_through [:browser, :superadmin, :csp_nonce]

    live_dashboard "/dashboard",
      metrics: GallformersWeb.Telemetry,
      ecto_repos: [Gallformers.Repo],
      csp_nonce_assign_key: %{script: :csp_nonce}
  end

  # Swoosh mailbox preview in development only
  if Application.compile_env(:gallformers, :dev_routes) do
    scope "/dev" do
      pipe_through :browser

      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end

    # The design system's living reference, and page mockups: proposed pages
    # made of the real components and data, so they render as the built page
    # would. Dev only; the modules live in dev/gallformers_web, compiled only
    # in the dev environment.
    scope "/dev", GallformersWeb.Dev do
      pipe_through :browser

      # The public pages' user and region hooks (not page-view tracking), so
      # mockups of public pages behave as the pages do.
      live_session :dev_mockups,
        on_mount: [
          {GallformersWeb.Live.UserAuth, :fetch_current_user},
          {GallformersWeb.Live.ContinentScope, :default}
        ] do
        live "/design-system", DesignSystemLive

        # Every Fact edit in the Facts panel (matter d3b0); read-only.
        live "/mockups/gall-facts/:id", Mockups.GallFactsLive
        live "/mockups/genus-facts/:name", Mockups.GenusFactsLive
        live "/mockups/species-facts/:id", Mockups.SpeciesFactsLive
      end
    end
  end
end
