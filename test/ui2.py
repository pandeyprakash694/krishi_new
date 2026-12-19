import re, io

R = r'D:\Flutter\live\final_release\lib'

def rw(rel, fn):
    p = R + '\\' + rel
    s = open(p, encoding='utf-8').read()
    n = fn(s)
    if n == s:
        print('NO CHANGE', rel)
    open(p, 'w', encoding='utf-8', newline='').write(n)

def rep(s, a, b, count=1):
    assert a in s, a
    return s.replace(a, b) if count == 0 else s.replace(a, b, count)

# --- theme: banner colours -----------------------------------------------------
def theme(s):
    s = rep(s, "  static const Color divider = Color(0xFF3A3630);\n",
            "  static const Color divider = Color(0xFF3A3630);\n"
            "  static const Color bannerStart = Color(0xFF3F4D38);\n"
            "  static const Color bannerEnd = Color(0xFF2F3A2B);\n"
            "  static const Color terracottaStart = Color(0xFF5E3D2E);\n"
            "  static const Color terracottaEnd = Color(0xFF47302A);\n")
    return s
rw(r'core\theme\app_theme.dart', theme)

# --- categories ----------------------------------------------------------------
def cats(s):
    s = rep(s, "[Color(0xFF2E7D32), Color(0xFF66BB6A)]", "[Color(0xFF3F4D38), Color(0xFF2F3A2B)]")
    s = rep(s, "[Color(0xFF0288D1), Color(0xFF4FC3F7)]", "[Color(0xFF5E3D2E), Color(0xFF47302A)]")
    s = rep(s, "[Color(0xFFE91E63), Color(0xFFFF80AB)]", "[Color(0xFF3F4D38), Color(0xFF2F3A2B)]")
    s = rep(s, "[Color(0xFF6A1B9A), Color(0xFFAB47BC)]", "[Color(0xFF5E3D2E), Color(0xFF47302A)]")
    return s
rw(r'core\doctor_categories.dart', cats)

# --- doctor home ---------------------------------------------------------------
def doctor(s):
    s = rep(s, "        backgroundColor: const Color(0xFF5B2C8D),\n        title: const Text('Doctor Panel'),",
               "        title: const Text('Doctor Panel'),")
    s = rep(s, "selectedItemColor: const Color(0xFF5B2C8D),\n        unselectedItemColor: Colors.grey,",
               "selectedItemColor: AppTheme.primary,\n        unselectedItemColor: AppTheme.textMuted,")
    s = rep(s, "colors: [AppTheme.primary.withOpacity(0.8), AppTheme.primary],",
               "colors: [AppTheme.bannerStart, AppTheme.bannerEnd],")
    s = rep(s, "color: AppTheme.primary.withOpacity(0.3),\n            blurRadius: 10,",
               "color: Colors.black.withOpacity(0.25),\n            blurRadius: 10,")
    s = rep(s, "? const [Color(0xFF0B4F6C), Color(0xFF1A759F)]\n                      : const [Color(0xFF1B5E20), Color(0xFF2E7D32)],",
               "? const [AppTheme.terracottaStart, AppTheme.terracottaEnd]\n                      : const [AppTheme.bannerStart, AppTheme.bannerEnd],")
    s = rep(s, "gradient: const LinearGradient(\n          colors: [Color(0xFF5B2C8D), Color(0xFF1E88E5)],",
               "gradient: const LinearGradient(\n          colors: [AppTheme.bannerStart, AppTheme.bannerEnd],")
    s = rep(s, "Colors.indigo.shade700", "AppTheme.primary")
    s = rep(s, "color: Colors.indigo.withValues(alpha: 0.16)", "color: AppTheme.primary.withValues(alpha: 0.16)")
    s = rep(s, "color: isOnline ? Colors.greenAccent : Colors.white54,", "color: isOnline ? AppTheme.primary : AppTheme.textMuted,")
    s = rep(s, "activeColor: Colors.greenAccent,", "activeColor: AppTheme.primary,")
    return s
rw(r'screens\doctor\doctor_home_screen.dart', doctor)

# --- marketplace bridge --------------------------------------------------------
def bridge(s):
    s = rep(s, "colors: [Color(0xFF1E88E5), Color(0xFF5B2C8D)],", "colors: [AppTheme.terracottaStart, AppTheme.terracottaEnd],")
    s = rep(s, "backgroundColor: Colors.white,\n                  foregroundColor: AppTheme.primary,",
               "backgroundColor: AppTheme.primary,\n                  foregroundColor: AppTheme.onPrimary,")
    return s
rw(r'widgets\marketplace_bridge_panel.dart', bridge)

# --- glass / aurora background -------------------------------------------------
def glass(s):
    s = rep(s, "const Color _lightBg = Color(0xFFFDFCFE);", "const Color _lightBg = Color(0xFF1C1A17);")
    s = rep(s, "const Color _auroraGreen = Color(0xFFD1FAE5); // Mint", "const Color _auroraGreen = Color(0xFF2B3626);")
    s = rep(s, "const Color _auroraPurple = Color(0xFFEDE9FE); // Lavender", "const Color _auroraPurple = Color(0xFF3A2C24);")
    return s
rw(r'widgets\premium_glass_widgets.dart', glass)

# --- dashboard widgets ---------------------------------------------------------
def dash(s):
    s = rep(s, "this.colors = const [AppTheme.primary, AppTheme.primaryDark],",
               "this.colors = const [AppTheme.bannerStart, AppTheme.bannerEnd],")
    s = rep(s, "colors: [\n                        Colors.white,\n                        widget.baseColor.withOpacity(0.08)\n                      ],",
               "colors: [\n                        AppTheme.card,\n                        widget.baseColor.withOpacity(0.12)\n                      ],")
    s = rep(s, "colors: [\n                      Colors.white,\n                      widget.color.withOpacity(0.05)\n                    ],",
               "colors: [\n                      AppTheme.card,\n                      widget.color.withOpacity(0.10)\n                    ],")
    return s
rw(r'widgets\dashboard_widgets.dart', dash)

# --- farmer / auth -------------------------------------------------------------
rw(r'screens\farmer\tabs\dashboard_tab.dart',
   lambda s: rep(s, "colors: [AppTheme.primary, AppTheme.primaryDark],", "colors: [AppTheme.bannerStart, AppTheme.bannerEnd],"))
rw(r'screens\auth\login_screen.dart',
   lambda s: rep(s, "colors: [AppTheme.primary, AppTheme.primaryDark],", "colors: [AppTheme.background, AppTheme.surface],"))

def book(s):
    s = rep(s, "? const [Color(0xFF0B4F6C), Color(0xFF1A759F)]\n                             : const [Color(0xFF1A1B5E), AppTheme.primary],",
               "? const [AppTheme.terracottaStart, AppTheme.terracottaEnd]\n                             : const [AppTheme.bannerStart, AppTheme.bannerEnd],") if "? const [Color(0xFF0B4F6C), Color(0xFF1A759F)]\n                             : const [Color(0xFF1A1B5E), AppTheme.primary]," in s else s
    s = re.sub(r"\? const \[Color\(0xFF0B4F6C\), Color\(0xFF1A759F\)\]\s*:\s*const \[Color\(0xFF1A1B5E\), AppTheme\.primary\],",
               "? const [AppTheme.terracottaStart, AppTheme.terracottaEnd]\n                            : const [AppTheme.bannerStart, AppTheme.bannerEnd],", s)
    s = rep(s, "colors: [Color(0xFF1A1B5E), AppTheme.primary],", "colors: [AppTheme.bannerStart, AppTheme.bannerEnd],")
    return s
rw(r'screens\farmer\book_appointment_screen.dart', book)

def home(s):
    s = re.sub(r"const \[Color\(0xFF2E7D32\), AppTheme\.primary\], // Green \(Agri focus\)\s*"
               r"const \[Color\(0xFFF57C00\), Color\(0xFFFFB74D\)\], // Vibrant Orange\s*"
               r"const \[Color\(0xFF1E88E5\), Color\(0xFF64B5F6\)\], // Calm Blue\s*"
               r"const \[Color\(0xFFD32F2F\), Color\(0xFFEF5350\)\], // Energetic Red\s*"
               r"const \[Color\(0xFF6A1B9A\), Color\(0xFFAB47BC\)\], // Premium Purple",
               "const [AppTheme.bannerStart, AppTheme.bannerEnd],\n"
               "      const [AppTheme.terracottaStart, AppTheme.terracottaEnd],\n"
               "      const [Color(0xFF3A3F2C), Color(0xFF2B2F20)],\n"
               "      const [Color(0xFF4A3A2E), Color(0xFF382C24)],\n"
               "      const [Color(0xFF34402F), Color(0xFF273022)],", s)
    s = rep(s, "leading: Icon(Icons.health_and_safety, color: Colors.purple),", "leading: Icon(Icons.health_and_safety, color: AppTheme.primary),")
    return s
rw(r'screens\farmer\tabs\home_tab.dart', home)
print('done')
