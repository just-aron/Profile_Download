// KaTalkPlus ad blocker (ported from MultiKaTalkAdBlock)
// Blocks KakaoTalk's in-app ads (ADFit / Bizboard) by turning the app-side
// "ad received" delegate callbacks into no-ops, so ad data never reaches the UI.
// Built against KakaoTalk 26.10.0 class names (Swift mangled names); a class or
// selector that does not exist in another version is simply skipped and logged.
//
// Log:    $HOME/Documents/MultiKaTalkAdBlock.log   (what was hooked / blocked)
// Config: $HOME/Documents/MultiKaTalkAdBlock.cfg   (optional)
//         "off:all"        -> disable every hook
//         "off:<Key>"      -> disable one hook, e.g.  off:ChatsListAd
//         (one entry per line; keys are the 2nd column of the table below)
//
// No SDK headers needed (declarations below); uses only the ObjC runtime.

typedef struct objc_class *Class;
typedef struct objc_object *id;
typedef struct objc_selector *SEL;
typedef struct objc_method *Method;
typedef void (*IMP)(void);

Class objc_getClass(const char *name);
SEL sel_registerName(const char *name);
const char *sel_getName(SEL s);
Method class_getInstanceMethod(Class c, SEL s);
const char *method_getTypeEncoding(Method m);
IMP class_replaceMethod(Class c, SEL s, IMP imp, const char *types);
const char *object_getClassName(id obj);
IMP method_getImplementation(Method m);
Class class_getSuperclass(Class c);
Class object_getClass(id obj);
void objc_msgSend(void);
typedef struct { double w, h; } Sz;
typedef struct { double x, y, w, h; } Rc;
#define MSG(ret, ...) ((ret (*)(__VA_ARGS__))objc_msgSend)

int open(const char *path, int flags, ...);
long read(int fd, void *buf, unsigned long n);
long write(int fd, const void *buf, unsigned long n);
int close(int fd);
long lseek(int fd, long off, int whence);
int ftruncate(int fd, long len);
char *getenv(const char *name);
long time(long *t);
int getpid(void);
const void *_dyld_get_image_header(unsigned int index);
int snprintf(char *buf, unsigned long n, const char *fmt, ...);
char *strstr(const char *h, const char *n);
struct tm_ { int sec, min, hour, mday, mon, year, wday, yday, isdst; long gmtoff; const char *zone; };
struct tm_ *gmtime_r(const long *t, struct tm_ *out);

static void flog(const char *msg) {
    const char *home = getenv("HOME");
    if (!home) return;
    char path[1024];
    snprintf(path, sizeof path, "%s/Documents/MultiKaTalkAdBlock.log", home);
    int fd = open(path, 0x0001 | 0x0008 | 0x0200, 0644); // O_WRONLY|O_APPEND|O_CREAT
    if (fd < 0) return;
    if (lseek(fd, 0, 2) > 1000000) ftruncate(fd, 0);
    long t = time(0);
    struct tm_ tm;
    gmtime_r(&t, &tm);
    char line[900];
    int n = snprintf(line, sizeof line, "%04d-%02d-%02d %02d:%02d:%02d UTC pid=%d %s\n",
                     tm.year + 1900, tm.mon + 1, tm.mday, tm.hour, tm.min, tm.sec, getpid(), msg);
    if (n > 0) write(fd, line, (unsigned long)(n < (int)sizeof line ? n : (int)sizeof line - 1));
    close(fd);
}

static char g_cfg[4096];

static void load_cfg(void) {
    g_cfg[0] = 0;
    const char *home = getenv("HOME");
    if (!home) return;
    char path[1024];
    snprintf(path, sizeof path, "%s/Documents/MultiKaTalkAdBlock.cfg", home);
    int fd = open(path, 0x0000);
    if (fd < 0) return;
    long n = read(fd, g_cfg, sizeof g_cfg - 1);
    close(fd);
    g_cfg[n > 0 ? n : 0] = 0;
}

static int is_off(const char *key) {
    if (!g_cfg[0]) return 0;
    if (strstr(g_cfg, "off:all")) return 1;
    char needle[96];
    snprintf(needle, sizeof needle, "off:%s", key);
    return strstr(g_cfg, needle) != 0;
}

static int g_blocked_logged = 0;

// Short status kept in NSUserDefaults so the view dump can show which build of
// this file is running and whether the hard-to-see hooks fired.
static int g_news_ready, g_news_hits, g_more_fails;
static char g_seen_sections[700];
static void save_status(void) {
    char t[900];
    id info = MSG(id, id, SEL)((id)objc_getClass("NSBundle"), sel_registerName("mainBundle"));
    id vkey = MSG(id, id, SEL, const char *)((id)objc_getClass("NSString"), sel_registerName("stringWithUTF8String:"), "CFBundleShortVersionString");
    id ver = MSG(id, id, SEL, id)(info, sel_registerName("objectForInfoDictionaryKey:"), vkey);
    const char *v = ver ? MSG(const char *, id, SEL)(ver, sel_registerName("UTF8String")) : "?";
    snprintf(t, sizeof t, "b4 v%s news=%d/%d more=%d sec:%s", v, g_news_ready, g_news_hits, g_more_fails, g_seen_sections);
    id str = MSG(id, id, SEL, const char *)((id)objc_getClass("NSString"), sel_registerName("stringWithUTF8String:"), t);
    id key = MSG(id, id, SEL, const char *)((id)objc_getClass("NSString"), sel_registerName("stringWithUTF8String:"), "ktp_ad_status");
    id ud = MSG(id, id, SEL)((id)objc_getClass("NSUserDefaults"), sel_registerName("standardUserDefaults"));
    MSG(void, id, SEL, id, id)(ud, sel_registerName("setObject:forKey:"), str, key);
}

// Every hooked callback has the shape  -(void)callback:(id)arg
static void blocked(id self, SEL cmd, id arg) {
    (void)arg;
    if (g_blocked_logged < 80) {
        g_blocked_logged++;
        char msg[400];
        snprintf(msg, sizeof msg, "blocked %s %s", object_getClassName(self), sel_getName(cmd));
        flog(msg);
    }
}

// More tab: swallowing the callback leaves the reserved space. Tell the app the
// load failed instead, so it publishes "no ad" itself.
static void blocked_as_failure(id self, SEL cmd, id arg) {
    blocked(self, cmd, arg);
    id domain = MSG(id, id, SEL, const char *)((id)objc_getClass("NSString"), sel_registerName("stringWithUTF8String:"), "KTPAdBlock");
    id err = MSG(id, id, SEL, id, long, id)((id)objc_getClass("NSError"),
                 sel_registerName("errorWithDomain:code:userInfo:"), domain, -1, (id)0);
    g_more_fails++;
    save_status();
    MSG(void, id, SEL, id, id)(self, sel_registerName("nativeAdLoaderDidFailToReceiveAd:error:"), arg, err);
}

struct hook { const char *key; const char *cls; const char *sel; };

static const struct hook hooks[] = {
    // Bizboard banners (friends / chats / open chat tabs)
    {"BizboardBase",     "_TtC11TalkAppBase15BizboardManager",                      "bizBoardProviderDidReceiveAd:"},
    {"ChatsBizboard",    "_TtC9KakaoTalk20ChatsBizboardManager",                    "bizBoardProviderDidReceiveAd:"},
    {"OpenChatsBizboard","_TtC9KakaoTalk24OpenChatsBizboardManager",                "bizBoardProviderDidReceiveAd:"},
    {"OpenChatsTab",     "_TtC9KakaoTalk27OpenChatsTabBizboardManager",             "bizBoardProviderDidReceiveAd:"},
    {"FriendBizboard",   "_TtC17FriendsFeedDomain21FriendBizboardManager",          "bizBoardProviderDidReceiveAd:"},
    {"FriendListBizboard","_TtC17FriendsFeedDomain25FriendListBizboardManager",     "bizBoardProviderDidReceiveAd:"},
    {"GlobalBizboard",   "_TtC9KakaoTalk21GlobalBizboardManager",                   "adViewDidReceiveAd:"},
    // Native / list ads
    {"ChatsListAd",      "_TtC9KakaoTalk18ChatsListAdService",                      "nativeAdLoaderDidReceiveAd:"},
    {"BirthdayFriends",  "_TtC7Friends30BirthdayFriendsBizboardManager",            "nativeAdLoaderDidReceiveAd:"},
    {"BirthdayList",     "_TtC23FriendsFeedPresentation34FriendsBirthdayListBizboardManager", "nativeAdLoaderDidReceiveAd:"},
    {"FriendFeedAd",     "_TtC15FriendsFeedDataP33_833E56AAC4A2454FD0B5AFA8BEFB5F9517FeedADLoadHandler", "friendFeedAdLoaderDidReceiveAd:"},
    {"OpenChatFeedAd",   "_TtC8OpenLink27OpenChatFeedAdCellViewModel",              "threadAdLoaderDidReceiveAd:"},
    {"OpenChatListBanner","_TtC8OpenLinkP33_1DB0A36F79B52207651242425005DB9B27OpenChatListBannerAdService", "nativeAdLoaderDidReceiveAd:"},
    {"MoreTabNative",    "_TtC9KakaoTalk23MoreTabNativeADProvider",                 "nativeAdLoaderDidReceiveAd:"},
    {"MoreTabNativeS",   "_TtC9KakaoTalk23MoreTabNativeADProvider",                 "nativeAdLoaderDidReceiveAds:"},
    {"MoreTabLocal",     "_TtC9KakaoTalk30MoreTabLocalBizboardADProvider",          "nativeAdLoaderDidReceiveAd:"},
    {"MoreTabLocalS",    "_TtC9KakaoTalk30MoreTabLocalBizboardADProvider",          "nativeAdLoaderDidReceiveAds:"},
    {"PlusFriend",       "_TtC10PlusFriend24PlusFriendDataController",              "nativeAdLoaderDidReceiveAds:"},
    {"BrandChip",        "_TtC11TalkAppBaseP33_65BFABE6C24503B800EA911456D182DF27BrandChipADLoaderSDKWrapper", "brandChipAdLoaderDidReceiveAd:"},
    {"ShortForm",        "_TtC16ShortFormTabDataP33_3084A0625F7B2C07971A8A4421FE874E17ShortFormADLoader", "shortFormNativeAdLoaderDidReceiveAd:"},
};


// ---------------------------------------------------------------------------
// Collapse the empty slot a banner leaves behind.
// Banner cells get hidden and report zero height when the system asks them.
// No table reloads and no delegate height overrides: those froze the open chat
// tab. Open-chat-only banner classes are deliberately left alone.
// ---------------------------------------------------------------------------
struct cellhook { const char *key; const char *cls; char kind; }; // T table cell, C collection cell, V plain view
static const struct cellhook cellhooks[] = {
    {"CellGlobalBizBoard", "_TtC9KakaoTalk18GlobalBizBoardCell",               'T'},
    {"CellBizboard",       "_TtC11TalkAppBase12BizboardCell",                  'T'},
    {"CellChatsGlobal",    "_TtC11TalkAppBase23ChatsGlobalBizboardCell",       'T'},
    {"CellChatsListAd",    "_TtC9KakaoTalk15ChatsListAdCell",                  'T'},
    {"CollBizboard",       "_TtC11TalkAppBase41BizboardCollectionCellWithoutSoundManager", 'C'},
    {"CollGlobal",         "_TtC11TalkAppBase28GlobalBizboardCollectionCell",  'C'},
    {"CollChatListAd",     "_TtC9KakaoTalk24ChatListADCollectionCell",         'C'},
};
#define NCELL (sizeof cellhooks / sizeof cellhooks[0])

struct ohook { Class cls; SEL sel; IMP orig; };
static struct ohook g_o[64];
static int g_no;
static Class g_cellcls[NCELL];

static IMP find_orig(id self, SEL cmd) {
    for (Class c = object_getClass(self); c; c = class_getSuperclass(c))
        for (int i = 0; i < g_no; i++)
            if (g_o[i].cls == c && g_o[i].sel == cmd) return g_o[i].orig;
    return 0;
}

static SEL s_responds, s_numItems, s_superview, s_setHidden, s_setClips,
           s_perform, s_layoutOf, s_invalidate, s_frame, s_setFrame,
           s_indexPathForCell, s_section, s_row, s_delegate, s_dataSource, s_numRows,
           s_reloadData, s_class, s_height;

static int responds(id o, SEL s) { return MSG(char, id, SEL, SEL)(o, s_responds, s) != 0; }

// ---- Table rows: the delegate decides the height, so answer 0 for the banner row.
// Never asks the table for a cell from inside a height callback.
struct slot { id tv; long sec, row, count; };
static struct slot g_slots[16]; // several banner rows can share one table
static int g_nslot, g_reloads;

static long rows_in(id tv, long sec) {
    id ds = MSG(id, id, SEL)(tv, s_dataSource);
    return ds ? MSG(long, id, SEL, id, long)(ds, s_numRows, tv, sec) : -1;
}

static int g_depth; // lets a [super tableView:heightForRow...] call reach the next original

static double h_rowHeight(id self, SEL cmd, id tv, id ip) {
    if (g_depth == 0 && ip) {
        for (int i = 0; i < g_nslot; i++) {
            if (g_slots[i].tv != tv) continue;
            if (MSG(long, id, SEL)(ip, s_section) == g_slots[i].sec &&
                MSG(long, id, SEL)(ip, s_row) == g_slots[i].row &&
                rows_in(tv, g_slots[i].sec) == g_slots[i].count) // rows changed: don't guess
                return 0.0;
        }
    }
    IMP o = 0;
    int skip = g_depth;
    for (Class c = object_getClass(self); c && !o; c = class_getSuperclass(c))
        for (int i = 0; i < g_no; i++)
            if (g_o[i].cls == c && g_o[i].sel == cmd) { if (skip-- == 0) o = g_o[i].orig; break; }
    if (!o) return -1.0; // UITableViewAutomaticDimension
    g_depth++;
    double h = ((double (*)(id, SEL, id, id))o)(self, cmd, tv, ip);
    g_depth--;
    return h;
}

static void hook_delegate(id tv) {
    id dg = MSG(id, id, SEL)(tv, s_delegate);
    if (!dg) return;
    Class c = MSG(Class, id, SEL)(dg, s_class);
    Method m = class_getInstanceMethod(c, s_height);
    char msg[300];
    if (!m) {
        snprintf(msg, sizeof msg, "delegate %s has no heightForRow", object_getClassName(dg));
        flog(msg);
        return;
    }
    if (method_getImplementation(m) == (IMP)h_rowHeight || g_no >= 64) return;
    g_o[g_no].cls = c; g_o[g_no].sel = s_height; g_o[g_no].orig = method_getImplementation(m);
    g_no++;
    class_replaceMethod(c, s_height, (IMP)h_rowHeight, method_getTypeEncoding(m));
    snprintf(msg, sizeof msg, "hooked row height on %s", object_getClassName(dg));
    flog(msg);
}

static void collapse_row(id tv, id cell) {
    id ip = MSG(id, id, SEL, id)(tv, s_indexPathForCell, cell);
    if (!ip) return;
    long sec = MSG(long, id, SEL)(ip, s_section), row = MSG(long, id, SEL)(ip, s_row);
    long count = rows_in(tv, sec);
    int k = 0;
    while (k < g_nslot && !(g_slots[k].tv == tv && g_slots[k].sec == sec && g_slots[k].row == row)) k++;
    if (k < g_nslot && g_slots[k].count == count) return;
    if (g_reloads >= 24) return; // hard stop: a reload can never loop
    if (k == 16) k = 0;
    if (k == g_nslot) g_nslot++;
    g_slots[k].tv = tv; g_slots[k].sec = sec; g_slots[k].row = row; g_slots[k].count = count;
    g_reloads++;
    char msg[300];
    snprintf(msg, sizeof msg, "collapse row %ld/%ld of %ld cell=%s", sec, row, count, object_getClassName(cell));
    flog(msg);
    hook_delegate(tv);
    MSG(void, id, SEL, SEL, id, double)(tv, s_perform, s_reloadData, 0, 0.0);
}

// Each banner collection cell may request one relayout, 24 per process at most.
static id g_seen[24];
static int g_nseen;

static void collapse_slot(id self) {
    MSG(void, id, SEL, char)(self, s_setHidden, 1);
    MSG(void, id, SEL, char)(self, s_setClips, 1);
    id prev = self, v = MSG(id, id, SEL)(self, s_superview);
    for (int depth = 0; v && depth < 12; depth++) {
        if (responds(v, s_indexPathForCell)) {
            if (responds(v, sel_registerName("numberOfRowsInSection:"))) { collapse_row(v, prev); return; }   // UITableView
            if (responds(v, s_numItems)) {                                   // UICollectionView
                for (int i = 0; i < g_nseen; i++) if (g_seen[i] == self) return;
                if (g_nseen >= 24) return;
                g_seen[g_nseen++] = self;
                char msg[300];
                snprintf(msg, sizeof msg, "collapse collection item cell=%s", object_getClassName(self));
                flog(msg);
                id lay = MSG(id, id, SEL)(v, s_layoutOf);
                if (lay) MSG(void, id, SEL, SEL, id, double)(lay, s_perform, s_invalidate, 0, 0.0);
                return;
            }
        }
        prev = v;
        v = MSG(id, id, SEL)(v, s_superview);
    }
}

static void h_layoutSubviews(id self, SEL cmd) {
    IMP o = find_orig(self, cmd);
    if (o) ((void (*)(id, SEL))o)(self, cmd);
    collapse_slot(self);
}
static id h_preferredAttrs(id self, SEL cmd, id attrs) {
    IMP o = find_orig(self, cmd);
    id r = o ? ((id (*)(id, SEL, id))o)(self, cmd, attrs) : attrs;
    if (r) {
        Rc f = MSG(Rc, id, SEL)(r, s_frame);
        f.h = 0.1; // not 0: a zero size can be ignored by self-sizing layouts
        MSG(void, id, SEL, Rc)(r, s_setFrame, f);
    }
    return r;
}
static Sz h_sysFit(id self, SEL cmd, Sz size, float hp, float vp) {
    IMP o = find_orig(self, cmd);
    Sz r = o ? ((Sz (*)(id, SEL, Sz, float, float))o)(self, cmd, size, hp, vp) : size;
    r.h = 0;
    return r;
}
static Sz h_sizeThatFits(id self, SEL cmd, Sz size) {
    IMP o = find_orig(self, cmd);
    Sz r = o ? ((Sz (*)(id, SEL, Sz))o)(self, cmd, size) : size;
    r.h = 0;
    return r;
}

static void install(Class c, SEL s, IMP imp, const char *key, const char *what) {
    Method m = class_getInstanceMethod(c, s);
    if (!m || g_no >= 64) return;
    g_o[g_no].cls = c; g_o[g_no].sel = s; g_o[g_no].orig = method_getImplementation(m);
    g_no++;
    class_replaceMethod(c, s, imp, method_getTypeEncoding(m));
    (void)key; (void)what;
}

static void init_selectors(void) {
    s_responds = sel_registerName("respondsToSelector:");
    s_numItems = sel_registerName("numberOfItemsInSection:");
    s_superview = sel_registerName("superview");
    s_setHidden = sel_registerName("setHidden:");
    s_setClips = sel_registerName("setClipsToBounds:");
    s_perform = sel_registerName("performSelector:withObject:afterDelay:");
    s_layoutOf = sel_registerName("collectionViewLayout");
    s_invalidate = sel_registerName("invalidateLayout");
    s_frame = sel_registerName("frame");
    s_setFrame = sel_registerName("setFrame:");
    s_indexPathForCell = sel_registerName("indexPathForCell:");
    s_section = sel_registerName("section");
    s_row = sel_registerName("row");
    s_delegate = sel_registerName("delegate");
    s_dataSource = sel_registerName("dataSource");
    s_numRows = sel_registerName("tableView:numberOfRowsInSection:");
    s_reloadData = sel_registerName("reloadData");
    s_class = sel_registerName("class");
    s_height = sel_registerName("tableView:heightForRowAtIndexPath:");
}

static void init_collapse(void) {
    SEL sLayout = sel_registerName("layoutSubviews");
    SEL sPref = sel_registerName("preferredLayoutAttributesFittingAttributes:");
    SEL sSys = sel_registerName("systemLayoutSizeFittingSize:withHorizontalFittingPriority:verticalFittingPriority:");
    SEL sFits = sel_registerName("sizeThatFits:");
    int ok = 0;
    for (unsigned i = 0; i < NCELL; i++) {
        const struct cellhook *h = &cellhooks[i];
        char msg[300];
        Class c = objc_getClass(h->cls);
        if (!c) { snprintf(msg, sizeof msg, "MISSING %s class-not-found", h->key); flog(msg); continue; }
        g_cellcls[i] = c;
        if (is_off(h->key)) continue;
        install(c, sLayout, (IMP)h_layoutSubviews, h->key, "layout");
        if (h->kind == 'C') {
            install(c, sPref, (IMP)h_preferredAttrs, h->key, "pref");
            install(c, sSys, (IMP)h_sysFit, h->key, "sys");
        } else {
            install(c, sSys, (IMP)h_sysFit, h->key, "sys");
            install(c, sFits, (IMP)h_sizeThatFits, h->key, "fits");
        }
        ok++;
    }
    char msg[200];
    snprintf(msg, sizeof msg, "collapse hooks v5: cells=%d methods=%d", ok, g_no);
    flog(msg);
}

// ---------------------------------------------------------------------------
// Ad cells that have no banner slot of their own: the ad item in the friend
// tab's "updated profiles" row and the ad posts in the news feed. Each sizes
// itself, so it is asked to be (nearly) zero in the direction its list scrolls.
// ---------------------------------------------------------------------------
struct adcell { const char *key, *cls; char axis; }; // W: horizontal row, H: vertical list
static const struct adcell adcells[] = {
    {"UpdateProfileAd", "_TtC13UpdateProfile23UpdateProfileADSlotCell",     'W'},
    {"NewsAd",          "_TtC23FriendsFeedPresentation16FriendFeedADCell",   'H'},
    {"NewsAdContents",  "_TtC23FriendsFeedPresentation18FeedADContentsCell", 'H'},
};
#define NADCELL (sizeof adcells / sizeof adcells[0])
static Class g_adcls[NADCELL];
static IMP g_adfit[NADCELL];

static id h_adFit(id self, SEL cmd, id attrs) {
    for (Class c = object_getClass(self); c; c = class_getSuperclass(c))
        for (unsigned i = 0; i < NADCELL; i++) {
            if (g_adcls[i] != c) continue;
            id out = ((id (*)(id, SEL, id))g_adfit[i])(self, cmd, attrs);
            Rc f = MSG(Rc, id, SEL)(out, s_frame);
            if (adcells[i].axis == 'W') f.w = 0.1; else f.h = 0.1;
            MSG(void, id, SEL, Rc)(out, s_setFrame, f);
            MSG(void, id, SEL, char)(out, s_setHidden, 1);
            MSG(void, id, SEL, char)(self, s_setClips, 1); // or the ad still draws over its neighbours
            return out;
        }
    return attrs;
}

static void init_adcells(void) {
    SEL fit = sel_registerName("preferredLayoutAttributesFittingAttributes:");
    for (unsigned i = 0; i < NADCELL; i++) {
        char msg[200];
        Class c = objc_getClass(adcells[i].cls);
        Method m = c ? class_getInstanceMethod(c, fit) : 0;
        if (!m) { snprintf(msg, sizeof msg, "MISSING %s", adcells[i].key); flog(msg); continue; }
        if (is_off(adcells[i].key)) continue;
        g_adcls[i] = c;
        g_adfit[i] = method_getImplementation(m);
        class_replaceMethod(c, fit, (IMP)h_adFit, method_getTypeEncoding(m));
    }
}

// ---------------------------------------------------------------------------
// News feed banner: its section has a fixed height, so the cell cannot shrink
// itself. A section whose group is exactly 100pt absolute (the banner cell's
// size) and is made by the app is rebuilt 0.1pt high. Every section the app
// makes is also noted (caller offset, a=absolute/o=other, height) for the dump.
// ---------------------------------------------------------------------------
static id (*g_sectionWithGroup)(id, SEL, id);
#define REBUILD_NEWS_BANNER 0

static void note_section(unsigned long off, char kind, int height) {
    char one[40];
    snprintf(one, sizeof one, " %lx:%c%d", off, kind, height);
    if (strstr(g_seen_sections, one)) return;
    int n = 0;
    while (g_seen_sections[n]) n++;
    if (n + 40 >= (int)sizeof g_seen_sections) return;
    snprintf(g_seen_sections + n, sizeof g_seen_sections - n, "%s", one);
    save_status();
}

static id h_sectionWithGroup(id self, SEL cmd, id group) {
    unsigned long lr = (unsigned long)__builtin_return_address(0);
    unsigned long base = (unsigned long)_dyld_get_image_header(0);
    unsigned long off = lr - base;
    if (group && lr > base && off < 0x8000000) { // called from the app itself
        id size = MSG(id, id, SEL)(group, sel_registerName("layoutSize"));
        id dim = MSG(id, id, SEL)(size, sel_registerName("heightDimension"));
        double height = MSG(double, id, SEL)(dim, sel_registerName("dimension"));
        int absolute = MSG(char, id, SEL)(dim, sel_registerName("isAbsolute")) != 0;
        note_section(off, absolute ? 'a' : 'o', (int)(height + 0.5));
        // TEST BUILD: rebuilding is off, to see whether it causes the freeze when
        // a profile in the "updated profiles" row is tapped. Sections are still noted.
        if (REBUILD_NEWS_BANNER && absolute && height > 99.5 && height < 100.5) {
            id dims = (id)objc_getClass("NSCollectionLayoutDimension");
            id w = MSG(id, id, SEL, double)(dims, sel_registerName("fractionalWidthDimension:"), 1.0);
            id h = MSG(id, id, SEL, double)(dims, sel_registerName("absoluteDimension:"), 0.1);
            id small = MSG(id, id, SEL, id, id)((id)objc_getClass("NSCollectionLayoutSize"),
                          sel_registerName("sizeWithWidthDimension:heightDimension:"), w, h);
            id item = MSG(id, id, SEL, id)((id)objc_getClass("NSCollectionLayoutItem"),
                          sel_registerName("itemWithLayoutSize:"), small);
            id items = MSG(id, id, SEL, id)((id)objc_getClass("NSArray"), sel_registerName("arrayWithObject:"), item);
            group = MSG(id, id, SEL, id, id)((id)objc_getClass("NSCollectionLayoutGroup"),
                          sel_registerName("horizontalGroupWithLayoutSize:subitems:"), small, items);
            flog("news banner section collapsed");
            g_news_hits++;
            save_status();
        }
    }
    return g_sectionWithGroup(self, cmd, group);
}

static void init_news_banner(void) {
    if (is_off("NewsBannerGap")) return;
    Class c = objc_getClass("NSCollectionLayoutSection");
    SEL sel = sel_registerName("sectionWithGroup:");
    Method m = c ? class_getInstanceMethod(object_getClass((id)c), sel) : 0;
    if (!m) { flog("MISSING NewsBannerGap"); return; }
    g_sectionWithGroup = (id (*)(id, SEL, id))method_getImplementation(m);
    class_replaceMethod(object_getClass((id)c), sel, (IMP)h_sectionWithGroup, method_getTypeEncoding(m));
    g_news_ready = 1;
}

// ---------------------------------------------------------------------------
// Optional: hide the "trending communities" feed on the open chat tab.
// Row heights and data stay as they are (zero heights made the posts overlap and
// load without end). The feed's cells are hidden and the scroll range is cut off
// where the feed starts.
// ---------------------------------------------------------------------------
typedef struct { double top, left, bottom, right; } Ins;
static void (*g_table_layout)(id, SEL);
static Class g_feed_ctrl, g_feed_header;
static id g_feed_tv;
static long g_feed_sec, g_feed_nsec;
static double g_base_bottom, g_set_bottom;
static SEL s_headerView, s_nsections, s_visible, s_count, s_at, s_rect, s_contentSize, s_inset, s_setInset;

static void show(id view, int visible) { MSG(void, id, SEL, char)(view, s_setHidden, !visible); }

static void h_tableLayout(id tv, SEL cmd) {
    g_table_layout(tv, cmd);
    id dg = MSG(id, id, SEL)(tv, s_delegate);
    if (!dg || MSG(Class, id, SEL)(dg, s_class) != g_feed_ctrl) return;

    long n = MSG(long, id, SEL)(tv, s_nsections);
    if (tv != g_feed_tv || n != g_feed_nsec) {           // find the feed's first section
        long sec = 0;
        for (; sec < n; sec++) {
            id h = MSG(id, id, SEL, long)(tv, s_headerView, sec);
            if (h && object_getClass(h) == g_feed_header) break;
        }
        if (sec >= n) return;                            // header not on screen yet
        g_feed_tv = tv; g_feed_sec = sec; g_feed_nsec = n;
        g_base_bottom = g_set_bottom = MSG(Ins, id, SEL)(tv, s_inset).bottom;
        char msg[200];
        snprintf(msg, sizeof msg, "hide community from section %ld of %ld", sec, n);
        flog(msg);
    }

    id cells = MSG(id, id, SEL)(tv, s_visible);
    for (long i = 0, c = MSG(long, id, SEL)(cells, s_count); i < c; i++) {
        id cell = MSG(id, id, SEL, long)(cells, s_at, i);
        id ip = MSG(id, id, SEL, id)(tv, s_indexPathForCell, cell);
        if (ip) show(cell, MSG(long, id, SEL)(ip, s_section) < g_feed_sec);
    }
    for (long sec = 0; sec < n; sec++) {
        id h = MSG(id, id, SEL, long)(tv, s_headerView, sec);
        if (h) show(h, sec < g_feed_sec);
    }

    // Stop scrolling where the feed begins.
    double start = MSG(Rc, id, SEL, long)(tv, s_rect, g_feed_sec).y;
    double total = MSG(Sz, id, SEL)(tv, s_contentSize).h;
    Ins in = MSG(Ins, id, SEL)(tv, s_inset);
    if (in.bottom - g_set_bottom > 0.5 || g_set_bottom - in.bottom > 0.5)
        g_base_bottom = in.bottom;                       // the app changed it
    double want = g_base_bottom - (total > start ? total - start : 0.0);
    g_set_bottom = want;
    if (in.bottom - want > 0.5 || want - in.bottom > 0.5) {
        in.bottom = want;
        MSG(void, id, SEL, Ins)(tv, s_setInset, in);
    }
}

static void init_hide_community(void) {
    g_feed_ctrl = objc_getClass("_TtC9KakaoTalk28OpenChatsTableViewController");
    g_feed_header = objc_getClass("_TtC8OpenLink23OpenChatsFeedHeaderView");
    Class table = objc_getClass("UITableView");
    SEL sLayout = sel_registerName("layoutSubviews");
    Method m = table ? class_getInstanceMethod(table, sLayout) : 0;
    if (!g_feed_ctrl || !g_feed_header || !m) { flog("MISSING HideCommunity class-not-found"); return; }
    s_headerView = sel_registerName("headerViewForSection:");
    s_nsections = sel_registerName("numberOfSections");
    s_visible = sel_registerName("visibleCells");
    s_count = sel_registerName("count");
    s_at = sel_registerName("objectAtIndex:");
    s_rect = sel_registerName("rectForSection:");
    s_contentSize = sel_registerName("contentSize");
    s_inset = sel_registerName("contentInset");
    s_setInset = sel_registerName("setContentInset:");
    g_table_layout = (void (*)(id, SEL))method_getImplementation(m);
    class_replaceMethod(table, sLayout, (IMP)h_tableLayout, method_getTypeEncoding(m));
    flog("hide community: on");
}

// Settings screen switches (KaTalkPlus.m).
static int setting(const char *name, int fallback) {
    id ud = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSUserDefaults"), sel_registerName("standardUserDefaults"));
    id key = ((id (*)(id, SEL, const char *))objc_msgSend)((id)objc_getClass("NSString"),
                sel_registerName("stringWithUTF8String:"), name);
    id val = ((id (*)(id, SEL, id))objc_msgSend)(ud, sel_registerName("objectForKey:"), key);
    if (!val) return fallback;
    return ((signed char (*)(id, SEL))objc_msgSend)(val, sel_registerName("boolValue")) != 0;
}

static void install_adblock(void);

__attribute__((constructor))
static void ktp_adblock_init(void) {
    int ads = setting("ktp_adblock_enabled", 0), community = setting("ktp_hide_community", 0);
    char state[80];
    snprintf(state, sizeof state, "settings: adblock=%d hidecommunity=%d", ads, community);
    flog(state);
    if (!ads && !community) return;
    init_selectors();
    if (community) init_hide_community();
    if (ads) install_adblock();
}

static void install_adblock(void) {
    load_cfg();
    int ok = 0, off = 0, missing = 0;
    for (unsigned i = 0; i < sizeof hooks / sizeof hooks[0]; i++) {
        const struct hook *h = &hooks[i];
        char msg[500];
        if (is_off(h->key)) { off++; continue; }
        Class c = objc_getClass(h->cls);
        SEL s = sel_registerName(h->sel);
        Method m = c ? class_getInstanceMethod(c, s) : 0;
        if (!m) {
            missing++;
            snprintf(msg, sizeof msg, "MISSING %s %s %s", h->key, c ? "selector-not-found" : "class-not-found", h->sel);
            flog(msg);
            continue;
        }
        IMP with = (IMP)blocked;
        if (strstr(h->key, "MoreTab") &&
            class_getInstanceMethod(c, sel_registerName("nativeAdLoaderDidFailToReceiveAd:error:")))
            with = (IMP)blocked_as_failure;
        class_replaceMethod(c, s, with, method_getTypeEncoding(m));
        ok++;
    }
    char msg[200];
    snprintf(msg, sizeof msg, "MultiKaTalkAdBlock loaded: hooked=%d disabled=%d missing=%d", ok, off, missing);
    flog(msg);
    init_collapse();
    init_adcells();
    init_news_banner();
    save_status();
}
