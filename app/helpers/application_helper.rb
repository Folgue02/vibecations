module ApplicationHelper
  # Render a money amount in a trip's currency. Defaults to the current page's
  # @vacation (set on every trip/event/stay page), so most call sites can just
  # write `money(amount)`.
  def money(amount, vacation = @vacation)
    Currency.format(amount, vacation&.currency || Currency::DEFAULT)
  end

  # Breadcrumbs: a view declares its trail at the top with `breadcrumb`, and the
  # layout renders it via `breadcrumbs`. Works like content_for — the template
  # runs before the layout, so the accumulated list is ready when the layout
  # asks for it. The last crumb is the current page and isn't linked.
  def breadcrumb(label, path = nil)
    (@breadcrumbs ||= []) << { label: label, path: path }
  end

  def breadcrumbs
    @breadcrumbs || []
  end

  THEME_META = {
    "light" => { label: "Light", description: "Clean and bright" },
    "dark" => { label: "Dark", description: "Easy on the eyes" },
    "sakura" => { label: "Sakura", description: "Soft pink blossoms" },
    "sakura_night" => { label: "Sakura Night", description: "Pale petals on a dark page" },
    "dark_sakura" => { label: "Dark Sakura", description: "Blossoms at midnight" },
    "tropical" => { label: "Tropical", description: "Deep jungle greens" },
    "deep_sea" => { label: "Deep Sea", description: "Calm ocean blues" },
    "sunset" => { label: "Sunset", description: "Coral dusk over dark skies" }
  }.freeze

  def theme_label(theme)
    THEME_META.dig(theme, :label) || theme.to_s.humanize
  end

  def theme_description(theme)
    THEME_META.dig(theme, :description)
  end

  # Inline SVG icons (Heroicons solid, 20x20) referenced by name, e.g. in
  # buttons via `icon(:trash)`. Inside a `.btn` the size is handled by CSS;
  # pass +classes+ for standalone use.
  ICONS = {
    plus: %(<path d="M10.75 4.75a.75.75 0 00-1.5 0v4.5h-4.5a.75.75 0 000 1.5h4.5v4.5a.75.75 0 001.5 0v-4.5h4.5a.75.75 0 000-1.5h-4.5v-4.5z"/>),
    pencil: %(<path d="M2.695 14.762l-1.262 3.155a.5.5 0 00.65.65l3.155-1.262a4 4 0 001.343-.886L17.5 5.501a2.121 2.121 0 00-3-3L3.58 13.419a4 4 0 00-.886 1.343z"/>),
    trash: %(<path fill-rule="evenodd" d="M8.75 1A2.75 2.75 0 006 3.75v.443c-.795.077-1.584.176-2.365.298a.75.75 0 10.23 1.482l.149-.022.841 10.518A2.75 2.75 0 007.596 19h4.807a2.75 2.75 0 002.742-2.53l.841-10.52.149.023a.75.75 0 00.23-1.482A41.03 41.03 0 0014 4.193V3.75A2.75 2.75 0 0011.25 1h-2.5zM10 4c.84 0 1.673.025 2.5.075V3.75c0-.69-.56-1.25-1.25-1.25h-2.5c-.69 0-1.25.56-1.25 1.25v.325C8.327 4.025 9.16 4 10 4zM8.58 7.72a.75.75 0 00-1.5.06l.3 7.5a.75.75 0 101.5-.06l-.3-7.5zm4.34.06a.75.75 0 10-1.5-.06l-.3 7.5a.75.75 0 101.5.06l.3-7.5z" clip-rule="evenodd"/>),
    check: %(<path fill-rule="evenodd" d="M16.704 4.153a.75.75 0 01.143 1.052l-8 10.5a.75.75 0 01-1.127.075l-4.5-4.5a.75.75 0 011.06-1.06l3.894 3.893 7.48-9.817a.75.75 0 011.05-.143z" clip-rule="evenodd"/>),
    save: %(<path fill-rule="evenodd" d="M4.5 3A1.5 1.5 0 003 4.5v11A1.5 1.5 0 004.5 17h11a1.5 1.5 0 001.5-1.5V6.414a1.5 1.5 0 00-.44-1.06l-1.914-1.915A1.5 1.5 0 0013.586 3H4.5zM6 4.5A.5.5 0 016.5 4h5a.5.5 0 01.5.5V7a.5.5 0 01-.5.5h-5A.5.5 0 016 7V4.5zM10 15a2.5 2.5 0 100-5 2.5 2.5 0 000 5z" clip-rule="evenodd"/>),
    x: %(<path d="M6.28 5.22a.75.75 0 00-1.06 1.06L8.94 10l-3.72 3.72a.75.75 0 101.06 1.06L10 11.06l3.72 3.72a.75.75 0 101.06-1.06L11.06 10l3.72-3.72a.75.75 0 00-1.06-1.06L10 8.94 6.28 5.22z"/>),
    send: %(<path d="M3.105 2.289a.75.75 0 00-.826.95l1.414 4.926A1.5 1.5 0 005.135 9.25h6.115a.75.75 0 010 1.5H5.135a1.5 1.5 0 00-1.442 1.086l-1.414 4.926a.75.75 0 00.826.95 28.896 28.896 0 0015.293-7.155.75.75 0 000-1.113A28.897 28.897 0 003.105 2.289z"/>),
    logout: %(<path fill-rule="evenodd" d="M3 4.25A2.25 2.25 0 015.25 2h5.5A2.25 2.25 0 0113 4.25v2a.75.75 0 01-1.5 0v-2a.75.75 0 00-.75-.75h-5.5a.75.75 0 00-.75.75v11.5c0 .414.336.75.75.75h5.5a.75.75 0 00.75-.75v-2a.75.75 0 011.5 0v2A2.25 2.25 0 0110.75 18h-5.5A2.25 2.25 0 013 15.75V4.25z" clip-rule="evenodd"/><path fill-rule="evenodd" d="M6 10a.75.75 0 01.75-.75h9.546l-1.048-.943a.75.75 0 111.004-1.114l2.5 2.25a.75.75 0 010 1.114l-2.5 2.25a.75.75 0 11-1.004-1.114l1.048-.943H6.75A.75.75 0 016 10z" clip-rule="evenodd"/>),
    login: %(<path fill-rule="evenodd" d="M17 4.25A2.25 2.25 0 0014.75 2h-5.5A2.25 2.25 0 007 4.25v2a.75.75 0 001.5 0v-2a.75.75 0 01.75-.75h5.5a.75.75 0 01.75.75v11.5a.75.75 0 01-.75.75h-5.5a.75.75 0 01-.75-.75v-2a.75.75 0 00-1.5 0v2A2.25 2.25 0 009.25 18h5.5A2.25 2.25 0 0017 15.75V4.25z" clip-rule="evenodd"/><path fill-rule="evenodd" d="M1 10a.75.75 0 01.75-.75h9.546l-1.048-.943a.75.75 0 111.004-1.114l2.5 2.25a.75.75 0 010 1.114l-2.5 2.25a.75.75 0 11-1.004-1.114l1.048-.943H1.75A.75.75 0 011 10z" clip-rule="evenodd"/>),
    pin: %(<path fill-rule="evenodd" d="M9.69 18.933l.003.001C9.89 19.02 10 19 10 19s.11.02.308-.066l.002-.001.006-.003.018-.008a5.741 5.741 0 00.281-.14c.186-.096.446-.24.757-.433.62-.384 1.445-.966 2.274-1.765C15.302 14.988 17 12.493 17 9A7 7 0 103 9c0 3.492 1.698 5.988 3.355 7.584a13.731 13.731 0 002.273 1.765 11.842 11.842 0 00.976.544l.062.029.018.008.006.003zM10 11.25a2.25 2.25 0 100-4.5 2.25 2.25 0 000 4.5z" clip-rule="evenodd"/>),
    clock: %(<path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm.75-13a.75.75 0 00-1.5 0v5c0 .414.336.75.75.75h4a.75.75 0 000-1.5h-3.25V5z" clip-rule="evenodd"/>),
    chevron: %(<path fill-rule="evenodd" d="M8.22 5.22a.75.75 0 011.06 0l4.25 4.25a.75.75 0 010 1.06l-4.25 4.25a.75.75 0 01-1.06-1.06L11.94 10 8.22 6.28a.75.75 0 010-1.06z" clip-rule="evenodd"/>),
    arrow_left: %(<path fill-rule="evenodd" d="M17 10a.75.75 0 01-.75.75H5.612l4.158 3.96a.75.75 0 11-1.04 1.08l-5.5-5.25a.75.75 0 010-1.08l5.5-5.25a.75.75 0 111.04 1.08L5.612 9.25H16.25A.75.75 0 0117 10z" clip-rule="evenodd"/>),
    arrow_up: %(<path fill-rule="evenodd" d="M10 17a.75.75 0 01-.75-.75V5.612L5.29 9.77a.75.75 0 01-1.08-1.04l5.25-5.5a.75.75 0 011.08 0l5.25 5.5a.75.75 0 11-1.08 1.04L10.75 5.612V16.25A.75.75 0 0110 17z" clip-rule="evenodd"/>),
    arrow_down: %(<path fill-rule="evenodd" d="M10 3a.75.75 0 01.75.75v10.638l4.96-4.158a.75.75 0 011.08 1.04l-5.25 5.5a.75.75 0 01-1.08 0l-5.25-5.5a.75.75 0 111.08-1.04l4.96 4.158V3.75A.75.75 0 0110 3z" clip-rule="evenodd"/>),
    dots: %(<path d="M6 10a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0zM11.5 10a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0zM17 10a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0z"/>),
    search: %(<path fill-rule="evenodd" d="M9 3.5a5.5 5.5 0 100 11 5.5 5.5 0 000-11zM2 9a7 7 0 1112.452 4.391l3.328 3.329a.75.75 0 11-1.06 1.06l-3.329-3.328A7 7 0 012 9z" clip-rule="evenodd"/>),
    list: %(<path d="M6 4.75A.75.75 0 016.75 4h10.5a.75.75 0 010 1.5H6.75A.75.75 0 016 4.75zM6 10a.75.75 0 01.75-.75h10.5a.75.75 0 010 1.5H6.75A.75.75 0 016 10zm0 5.25a.75.75 0 01.75-.75h10.5a.75.75 0 010 1.5H6.75a.75.75 0 01-.75-.75zM1.99 4.75a1 1 0 011-1H3a1 1 0 011 1v.01a1 1 0 01-1 1h-.01a1 1 0 01-1-1v-.01zM1.99 10a1 1 0 011-1H3a1 1 0 011 1v.01a1 1 0 01-1 1h-.01a1 1 0 01-1-1V10zm0 5.25a1 1 0 011-1H3a1 1 0 011 1v.01a1 1 0 01-1 1h-.01a1 1 0 01-1-1v-.01z"/>),
    warning: %(<path fill-rule="evenodd" d="M8.485 2.495c.673-1.167 2.357-1.167 3.03 0l6.28 10.875c.673 1.167-.17 2.625-1.516 2.625H3.72c-1.347 0-2.189-1.458-1.515-2.625L8.485 2.495zM10 5a.75.75 0 01.75.75v3.5a.75.75 0 01-1.5 0v-3.5A.75.75 0 0110 5zm0 9a1 1 0 100-2 1 1 0 000 2z" clip-rule="evenodd"/>),
    calendar: %(<path fill-rule="evenodd" d="M5.75 2a.75.75 0 01.75.75V4h7V2.75a.75.75 0 011.5 0V4h.25A2.75 2.75 0 0118 6.75v8.5A2.75 2.75 0 0115.25 18H4.75A2.75 2.75 0 012 15.25v-8.5A2.75 2.75 0 014.75 4H5V2.75A.75.75 0 015.75 2zm-1 5.5c-.69 0-1.25.56-1.25 1.25v6.5c0 .69.56 1.25 1.25 1.25h10.5c.69 0 1.25-.56 1.25-1.25v-6.5c0-.69-.56-1.25-1.25-1.25H4.75z" clip-rule="evenodd"/>),
    home: %(<path fill-rule="evenodd" d="M9.293 2.293a1 1 0 011.414 0l7 7A1 1 0 0117 11h-1v6a1 1 0 01-1 1h-2a1 1 0 01-1-1v-3a1 1 0 00-1-1H9a1 1 0 00-1 1v3a1 1 0 01-1 1H5a1 1 0 01-1-1v-6H3a1 1 0 01-.707-1.707l7-7z" clip-rule="evenodd"/>),
    money: %(<path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-13a1 1 0 10-2 0v.092a4.535 4.535 0 00-1.676.662C6.602 6.234 6 7.009 6 8c0 .99.602 1.765 1.324 2.246.48.32 1.054.545 1.676.662v1.941c-.391-.127-.68-.317-.843-.504a1 1 0 10-1.51 1.31c.562.649 1.413 1.076 2.353 1.253V15a1 1 0 102 0v-.092a4.535 4.535 0 001.676-.662C13.398 13.766 14 12.991 14 12c0-.99-.602-1.765-1.324-2.246A4.535 4.535 0 0011 9.092V7.151c.391.127.68.317.843.504a1 1 0 101.511-1.31c-.563-.649-1.413-1.076-2.354-1.253V5z" clip-rule="evenodd"/>),
    users: %(<path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM18 8a2 2 0 11-4 0 2 2 0 014 0zM14 15a4 4 0 00-8 0v3h8v-3zM6 8a2 2 0 11-4 0 2 2 0 014 0zM16 18v-3a5.972 5.972 0 00-.75-2.906A3.005 3.005 0 0119 15v3h-3zM4.75 12.094A5.973 5.973 0 004 15v3H1v-3a3 3 0 013.75-2.906z"/>),
    bell: %(<path fill-rule="evenodd" d="M10 2a6 6 0 00-6 6c0 1.887-.454 3.665-1.257 5.234a.75.75 0 00.515 1.076 32.91 32.91 0 003.256.508 3.5 3.5 0 006.972 0 32.903 32.903 0 003.256-.508.75.75 0 00.515-1.076A11.448 11.448 0 0116 8a6 6 0 00-6-6zM8.05 14.943a33.54 33.54 0 003.9 0 2 2 0 01-3.9 0z" clip-rule="evenodd"/>),
    mail: %(<path d="M3 4a2 2 0 00-2 2v1.161l8.441 4.221a1.25 1.25 0 001.118 0L19 7.162V6a2 2 0 00-2-2H3z"/><path d="M19 8.839l-7.77 3.885a2.75 2.75 0 01-2.46 0L1 8.839V14a2 2 0 002 2h14a2 2 0 002-2V8.839z"/>),
    user: %(<path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd"/>),
    flag: %(<path fill-rule="evenodd" d="M3 6a3 3 0 013-3h10a1 1 0 01.8 1.6L14.25 8l2.55 3.4A1 1 0 0116 13H6a1 1 0 00-1 1v3a1 1 0 11-2 0V6z" clip-rule="evenodd"/>),
    bolt: %(<path fill-rule="evenodd" d="M11.3 1.046A1 1 0 0112 2v5h4a1 1 0 01.82 1.573l-7 10A1 1 0 018 18v-5H4a1 1 0 01-.82-1.573l7-10a1 1 0 011.12-.38z" clip-rule="evenodd"/>),
    chat: %(<path fill-rule="evenodd" d="M10 3c-4.31 0-8 2.69-8 6 0 1.4.66 2.68 1.76 3.68-.05.72-.34 1.55-.98 2.28a.5.5 0 00.44.84c1.32-.16 2.4-.6 3.2-1.14C7.4 14.86 8.66 15 10 15c4.31 0 8-2.69 8-6s-3.69-6-8-6zm-3 7a1 1 0 110-2 1 1 0 010 2zm3 0a1 1 0 110-2 1 1 0 010 2zm3 0a1 1 0 110-2 1 1 0 010 2z" clip-rule="evenodd"/>),
    cog: %(<path fill-rule="evenodd" d="M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.53 1.53 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.53 1.53 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.53 1.53 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.532 1.532 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.53 1.53 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.53 1.53 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.53 1.53 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z" clip-rule="evenodd"/>),
    plane: %(<path d="M10.894 2.553a1 1 0 00-1.788 0l-7 14a1 1 0 001.169 1.409l5-1.429A1 1 0 009 15.571V11a1 1 0 112 0v4.571a1 1 0 00.725.962l5 1.428a1 1 0 001.17-1.408l-7-14z"/>),
    train: %(<path fill-rule="evenodd" d="M10 1c-2.21 0-4 .5-4 .5A2 2 0 004 3.5v7A2.5 2.5 0 006.5 13h.7l-1.6 2.4a1 1 0 001.66 1.11L8.7 14h2.6l1.44 2.51a1 1 0 001.66-1.11L12.8 13h.7A2.5 2.5 0 0016 10.5v-7a2 2 0 00-2-2S12.21 1 10 1zM7 4h6a1 1 0 011 1v2a1 1 0 01-1 1H7a1 1 0 01-1-1V5a1 1 0 011-1zm0 6a1 1 0 110 2 1 1 0 010-2zm6 0a1 1 0 110 2 1 1 0 010-2z" clip-rule="evenodd"/>),
    bus: %(<path fill-rule="evenodd" d="M4 3a2 2 0 00-2 2v7a2 2 0 001 1.73V16a1 1 0 002 0v-1h10v1a1 1 0 102 0v-2.27A2 2 0 0018 12V5a2 2 0 00-2-2H4zm0 2h12v3H4V5zm1.5 5a1.25 1.25 0 110 2.5 1.25 1.25 0 010-2.5zm9 0a1.25 1.25 0 110 2.5 1.25 1.25 0 010-2.5z" clip-rule="evenodd"/>),
    ferry: %(<path fill-rule="evenodd" d="M9 2a1 1 0 012 0v1h2a1 1 0 011 1v2.28l1.66.55a1 1 0 01.66 1.23l-1.2 4.2A3.5 3.5 0 0110 14a3.5 3.5 0 01-5.12-1.74l-1.2-4.2a1 1 0 01.66-1.23L6 6.28V4a1 1 0 011-1h2V2zm-1 3v1.61l2-.67 2 .67V5H8zm-3.2 11.4A3 3 0 007 17a3 3 0 003 0 3 3 0 003 0 3 3 0 002.2-.6 1 1 0 111.1 1.66A5 5 0 0113 19a5 5 0 01-3 0 5 5 0 01-3 0 5 5 0 01-3.3-.94 1 1 0 011.1-1.66z" clip-rule="evenodd"/>),
    map: %(<path fill-rule="evenodd" d="M7.5 2.1a1 1 0 01.7 0l4.3 1.54 3.19-1.46A1 1 0 0117 3.09v11.4a1 1 0 01-.58.9l-3.5 1.6a1 1 0 01-.75.02L7.85 15.5l-3.19 1.46A1 1 0 013 16.05V4.66a1 1 0 01.58-.91l3.92-1.65zM8 4.3v9.28l4 1.43V5.73L8 4.3z" clip-rule="evenodd"/>),
    car: %(<path fill-rule="evenodd" d="M4.6 4.6A2 2 0 016.5 3h7a2 2 0 011.9 1.6L16 8h.5A1.5 1.5 0 0118 9.5V14a1 1 0 01-1 1v1a1 1 0 11-2 0v-1H5v1a1 1 0 11-2 0v-1a1 1 0 01-1-1V9.5A1.5 1.5 0 013.5 8H4l.6-3.4zM6.5 5l-.5 3h8l-.5-3h-7zM5 10.5a1 1 0 110 2 1 1 0 010-2zm10 0a1 1 0 110 2 1 1 0 010-2z" clip-rule="evenodd"/>)
  }.freeze

  def icon(name, classes: nil)
    content_tag :svg, ICONS.fetch(name.to_sym).html_safe,
                class: classes, xmlns: "http://www.w3.org/2000/svg",
                viewBox: "0 0 20 20", fill: "currentColor", "aria-hidden": "true"
  end

  # A rounded-square avatar for +user+: their uploaded picture, or a fallback
  # tile showing the first letter of their email. Pass sizing via +classes+
  # (literal Tailwind classes so they're picked up by the build).
  # A small count pill for unread messages (nil when there's nothing unread).
  def unread_badge(count)
    count = count.to_i
    return if count.zero?

    content_tag :span, (count > 99 ? "99+" : count.to_s),
                class: "nav-count rounded-full px-1.5 py-0.5 text-xs font-medium leading-none shrink-0"
  end

  # The user's friend code as a muted "#12345" tag. Friend codes are unique, so
  # they disambiguate people who happen to share a display name.
  def friend_code_tag(user, extra_classes: nil)
    content_tag :span, "##{user.friend_code}", class: "text-app-muted #{extra_classes}".strip
  end

  # A user's display name followed by their muted friend code — for roster /
  # identity spots (member lists, the DM inbox and header) where two people might
  # share a name.
  def name_with_code(user)
    safe_join([ user.display_name, " ", friend_code_tag(user) ])
  end

  # Wraps content (or a user's name) in a link to their profile. Use the block
  # form to make an avatar/name markup clickable; the plain form links the name.
  def link_to_profile(user, html_options = {}, &block)
    return "" if user.nil?
    return link_to(user_path(user), html_options, &block) if block

    link_to user.display_name, user_path(user), html_options
  end

  # "Added by <avatar> <name>" — the adder's profile picture followed by a linked
  # name, or nil when the creator is unknown (legacy content). The avatar is
  # decoration; the name is the one target, and it fades rather than underlining,
  # like every other profile link. Render inside a flex row
  # (`items-center gap-1.5`) so the two align. Callers hide it for still-pending
  # suggestions, which already show their proposer.
  def added_by(record)
    return if record.created_by.nil?

    user = record.created_by
    safe_join([
      user_avatar(user, classes: "h-5 w-5 text-[10px]"),
      content_tag(:span, safe_join([ "Added by ", link_to_profile(user, class: "font-medium hover:opacity-80 transition") ]))
    ])
  end

  def user_avatar(user, classes: "h-8 w-8 text-sm")
    if user.avatar.attached?
      # Host-relative path (not image_tag's default _url) so avatars also resolve
      # in Turbo Stream broadcasts, which render without a request host.
      image_tag rails_blob_path(user.avatar, only_path: true), alt: user.display_name,
                class: "#{classes} rounded-lg object-cover shrink-0"
    else
      # No upload → a generated tile: the user's initials on a colour derived from
      # their name, so it's the same everywhere and across page loads.
      content_tag :span, avatar_initials(user.display_name),
                  class: "#{classes} rounded-lg grid place-items-center font-semibold text-white shrink-0",
                  style: "background-color: #{avatar_color(user.display_name)}"
    end
  end

  # Up to two uppercase initials for a name: first + last word (e.g. "Bob the
  # Builder" → "BB"), or the first two letters of a single word / handle.
  def avatar_initials(name)
    parts = name.to_s.strip.split(/\s+/)
    letters = parts.size >= 2 ? [ parts.first[0], parts.last[0] ] : name.to_s.strip.chars.first(2)
    letters.join.upcase
  end

  # A stable HSL background derived from the name — same name always maps to the
  # same colour. Lightness is kept mid-dark so white text reads on any theme.
  def avatar_color(name)
    hue = Digest::MD5.hexdigest(name.to_s).to_i(16) % 360
    "hsl(#{hue} 55% 45%)"
  end
end
