class AsanGuideSection {
  final String id;
  final String title;
  final String body;

  const AsanGuideSection({
    required this.id,
    required this.title,
    required this.body,
  });
}

/// Complete offline user & AI-grounding reference for Asan Studio.
/// Kept concise and accurate to ContentV2, CollectionV2, and Theme Contract v1.
class AsanStudioGuide {
  static const List<AsanGuideSection> enSections = [
    AsanGuideSection(
      id: 'getting-started',
      title: '1. Getting Started & Choosing a Theme',
      body:
          'Enter your site name, email, and language on the welcome screen, then pick a compatible Hugo theme. '
          'You can use bundled themes, browse community themes loaded live in the background, create a custom theme with AI, or import a public GitHub theme repository or local .zip theme package (Theme Contract v1).',
    ),
    AsanGuideSection(
      id: 'pages-blocks',
      title: '2. Pages & Content Blocks',
      body:
          'Pages appear in your website navigation menu (e.g., Home, About, Contact). Each page has a Title, an English lowercase URL slug (like "about-us"), Publish/Draft switch, SEO Meta Description, and stacked Content Blocks:\n'
          '• Rich Text: formatted headings (H2–H4), bold/italic text, alignment, inline images, and embedded galleries.\n'
          '• Image: single image with alignment (Start, Center, End) and size (Small, Medium, Large) plus alt text & caption.\n'
          '• Gallery: multiple photos displayed in Grid, List, or Masonry layout.\n'
          '• Collection View: dynamically shows items from one of your Collections (all items or a single highlighted item).',
    ),
    AsanGuideSection(
      id: 'collections-items',
      title: '3. Collections & Items',
      body:
          'Use Collections for repeating groups like Blog Posts, Portfolio Projects, Artworks, or Photo Albums.\n'
          '• Content collections support Grid or List layout, cover images, auto/manual excerpts, and custom fields (Text, Rich Text, Gallery, Categories/Tags, Links).\n'
          '• Gallery collections are built for visual series and support Grid or Masonry layouts.',
    ),
    AsanGuideSection(
      id: 'ai-assistant',
      title: '4. AI Content, Page, Theme & Help Assistant',
      body:
          'Click any sparkle (AI) button next to text fields, rich-text editors, image captions, pages, collections, or themes to draft copy, import raw lists into collections, generate SVG illustrations stored locally in /media/, or ask questions about Asan Studio. '
          'To use AI features, save your own Gemini API key: create one in Google AI Studio, copy it, paste it here and save. Signing in with Google is requested only for quick publishing.',
    ),
    AsanGuideSection(
      id: 'preview-export-publish',
      title: '5. Offline Preview, Backups & Publishing',
      body:
          'Asan Studio builds your static site locally in your browser/device with embedded Hugo—no internet is required to preview or download a static .zip package. '
          'You can download a full backup (.zip), back up theme & site data to GitHub using your GitHub username, or publish directly via Google quick publish, Cloudflare Pages, GitHub Pages (with username), ArvanCloud S3, or FTP/FTPS.',
    ),
  ];

  static const List<AsanGuideSection> faSections = [
    AsanGuideSection(
      id: 'getting-started',
      title: '۱. شروع کار و انتخاب قالب',
      body:
          'در صفحه اول نام سایت، ایمیل و زبان سایت را وارد کنید و یک قالب سازگار انتخاب کنید. '
          'قالب‌های آماده بلافاصله در دسترس هستند و قالب‌های آنلاین به‌صورت خودکار و تدریجی بارگذاری می‌شوند. همچنین می‌توانید با هوش مصنوعی قالب بسازید یا یک قالب استاندارد (فایل .zip یا مخزن عمومی گیت‌هاب) را درون‌ریزی کنید.',
    ),
    AsanGuideSection(
      id: 'pages-blocks',
      title: '۲. صفحات و بلوک‌های محتوا',
      body:
          'صفحات در منوی اصلی سایت نمایش داده می‌شوند (مثل خانه، درباره ما، تماس با ما). هر صفحه دارای عنوان، نشانی یکتای انگلیسی با حروف کوچک و خط تیره (مثل about-us)، وضعیت انتشار یا پیش‌نویس، توضیح سئو و مجموعه‌ای از بلوک‌های محتوا است:\n'
          '• متن پیشرفته (Rich Text): تیترهای H2 تا H4، درشت و کج، چیدمان متن، تصویر داخل متن و گالری.\n'
          '• تصویر (Image): نمایش یک تصویر با تنظیم اندازه، تراز، متن جایگزین و زیرنویس.\n'
          '• گالری (Gallery): نمایش چند تصویر در چیدمان شبکه‌ای، لیستی یا آجری.\n'
          '• نمایش کالکشن (Collection View): نمایش خودکار آیتم‌های یک کالکشن یا یک آیتم خاص در صفحه.',
    ),
    AsanGuideSection(
      id: 'collections-items',
      title: '۳. کالکشن‌ها و آیتم‌ها',
      body:
          'برای محتوای تکراری و دسته‌بندی‌شده مثل مقالات، نمونه کارها، آثار هنری یا آلبوم‌های عکس از کالکشن استفاده کنید.\n'
          '• کالکشن نوع محتوا (Content): مناسب مقاله و پروژه با چیدمان شبکه‌ای یا لیستی، تصویر کاور، خلاصه خودکار/دستی و فیلدهای دلخواه (متن، متن پیشرفته، گالری، دسته‌بندی و لینک).\n'
          '• کالکشن گالری (Gallery): ویژه مجموعه‌های تصویری با چیدمان شبکه‌ای یا آجری (Masonry).',
    ),
    AsanGuideSection(
      id: 'ai-assistant',
      title: '۴. هوش مصنوعی برای نگارش، تصویرسازی و راهنمایی',
      body:
          'در کنار فیلدهای متنی، ویرایشگر صفحه، مدیریت تصاویر، ساخت صفحه، ساخت کالکشن و بخش راهنما دکمه ستاره‌دار هوش مصنوعی قرار دارد. '
          'می‌توانید متن بنویسید، داده‌های خام را به کالکشن و آیتم تبدیل کنید، تصویر برداری بسازید یا درباره هر بخش آسان استودیو بپرسید. برای استفاده از امکانات هوش مصنوعی، کلید API جمینای خودتان را ذخیره کنید: در Google AI Studio یک کلید بسازید، آن را کپی کنید و اینجا بچسبانید و ذخیره کنید. ورود با حساب گوگل فقط برای انتشار سریع درخواست می‌شود.',
    ),
    AsanGuideSection(
      id: 'preview-export-publish',
      title: '۵. پیش‌نمایش آفلاین، پشتیبان‌گیری و انتشار',
      body:
          'ساخت سایت و پیش‌نمایش آن کاملاً آفلاین و با موتور داخلی Hugo انجام می‌شود. هر زمان می‌توانید فایل خروجی استاتیک (.zip) یا فایل پشتیبان کل سایت را دانلود کنید. '
          'برای انتشار روی وب می‌توانید با یک کلیک و حساب گوگل، نام کاربری گیت‌هاب، Cloudflare Pages، آروان‌کلاد یا هاست FTP/FTPS سایت خود را منتشر کنید.',
    ),
  ];

  static List<AsanGuideSection> sectionsFor(String localeCode) {
    return localeCode.toLowerCase() == 'fa' ? faSections : enSections;
  }

  static String promptContext(String localeCode) {
    final sections = sectionsFor(localeCode);
    return sections.map((s) => '${s.title}\n${s.body}').join('\n\n');
  }
}
