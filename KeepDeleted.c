// KaTalkPlus: deleted message viewer
// Keeps messages readable after they are deleted for everyone.

// Mach-O and VM declarations (no SDK headers).
struct mh64 { unsigned int magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, reserved; };
struct lcmd { unsigned int cmd, cmdsize; };
struct segcmd { unsigned int cmd, cmdsize; char segname[16]; unsigned long vmaddr, vmsize, fileoff, filesize;
                unsigned int maxprot, initprot, nsects, flags; };
struct sect { char sectname[16], segname[16]; unsigned long addr, size;
              unsigned int offset, align, reloff, nreloc, flags, r1, r2, r3; };
extern unsigned int mach_task_self_;
int vm_protect(unsigned int task, unsigned long addr, unsigned long size, int set_max, int prot);

typedef struct objc_class *Class;
typedef struct objc_object *id;
typedef struct objc_selector *SEL;
Class objc_getClass(const char *name);
SEL sel_registerName(const char *name);
void objc_msgSend(void);

unsigned int _dyld_image_count(void);
const char *_dyld_get_image_name(unsigned int i);
const void *_dyld_get_image_header(unsigned int i);
long _dyld_get_image_vmaddr_slide(unsigned int i);
void *dlopen(const char *path, int mode);
void *dlsym(void *handle, const char *name);
int strcmp(const char *a, const char *b);
char *strstr(const char *a, const char *b);

// A deleted message keeps its text; the app only adds 16384 to its type.
// Temporary triggers take that flag off again and mark text messages.
static int (*real_step)(void *stmt);
static const char *(*db_sql)(void *stmt);
static int (*db_busy)(void *stmt);
static void *(*db_handle)(void *stmt);
static int (*db_prepare)(void *db, const char *sql, int n, void **stmt, const char **tail);
static const unsigned char *(*db_column_text)(void *stmt, int col);
static long long (*db_column_int64)(void *stmt, int col);
static int (*db_finalize)(void *stmt);
static int (*db_exec)(void *db, const char *sql, void *cb, void *arg, char **err);

extern void ktp_registerDeletedMediaTime(long long sentAt);
extern void ktp_styleDeletedChatTable(id table);

static int g_keep_deleted = 0;
static int g_keep_edited = 0;

// Builds one trigger for every message table of this database.
static const char *const BUILD_TRIGGERS =
    "SELECT group_concat('CREATE TEMP TRIGGER IF NOT EXISTS \"ktp_keep_'||name||'\" "
    "AFTER UPDATE ON \"'||name||'\" WHEN (NEW.\"type\" & 16384) <> 0 BEGIN "
    "UPDATE \"'||name||'\" SET \"type\" = NEW.\"type\" & ~16384, \"message\" = "
    "CASE WHEN (NEW.\"type\" & ~16384) IN (1, 2, 3, 26, 27) AND NEW.\"message\" NOT LIKE ''\xE2\x80\x8B" "[삭제됨]%'' "
    "THEN ''\xE2\x80\x8B" "[삭제됨] '' || NEW.\"message\" ELSE NEW.\"message\" END "
    "WHERE rowid = NEW.rowid; ' || "
    "CASE WHEN EXISTS (SELECT 1 FROM pragma_table_info(m.name) WHERE name = 'sentAt') "
    "THEN 'INSERT OR IGNORE INTO temp.\"ktp_deleted_media\"(\"sentAt\",\"mtype\") "
    "SELECT NEW.\"sentAt\",(NEW.\"type\" & ~16384) WHERE (NEW.\"type\" & ~16384) IN (2, 3, 27); ' "
    "ELSE '' END || 'END;', ' ') "
    "FROM sqlite_master AS m WHERE type = 'table' AND name LIKE '%Message' "
    "AND name NOT LIKE '%Sending%' "
    "AND EXISTS (SELECT 1 FROM pragma_table_info(m.name) WHERE name = 'type') "
    "AND EXISTS (SELECT 1 FROM pragma_table_info(m.name) WHERE name = 'message')";

// Preserves original text when a text/reply message is edited in place.
static const char *const BUILD_EDIT_TRIGGERS =
    "SELECT group_concat('CREATE TEMP TRIGGER IF NOT EXISTS \"ktp_edit_'||name||'\" "
    "AFTER UPDATE OF \"message\" ON \"'||name||'\" "
    "WHEN (NEW.\"type\" & 16384) = 0 AND (OLD.\"type\" & 16384) = 0 "
    "AND (NEW.\"type\" & ~16384) IN (1, 26) "
    "AND OLD.\"message\" IS NOT NULL AND NEW.\"message\" IS NOT NULL "
    "AND OLD.\"message\" <> '''' AND NEW.\"message\" <> '''' "
    "AND OLD.\"message\" <> NEW.\"message\" "
    "AND NEW.\"message\" NOT LIKE ''%\xE2\x80\x8B" "[수정 전]%'' "
    "AND NEW.\"message\" NOT LIKE ''\xE2\x80\x8B" "[삭제됨]%'' "
    "BEGIN "
    "UPDATE \"'||name||'\" SET \"message\" = NEW.\"message\" || char(10) || ''\xE2\x80\x8B" "[수정 전] '' || OLD.\"message\" "
    "WHERE rowid = NEW.rowid; END;', ' ') "
    "FROM sqlite_master AS m WHERE type = 'table' AND name LIKE '%Message' "
    "AND name NOT LIKE '%Sending%' "
    "AND EXISTS (SELECT 1 FROM pragma_table_info(m.name) WHERE name = 'type') "
    "AND EXISTS (SELECT 1 FROM pragma_table_info(m.name) WHERE name = 'message')";

static void exec_trigger_builder(void *db, const char *builder_sql) {
    if (!db || !builder_sql) return;
    void *stmt = 0;
    if (db_prepare(db, builder_sql, -1, &stmt, 0) != 0 || !stmt) return;
    if (real_step(stmt) == 100) { // SQLITE_ROW
        const unsigned char *script = db_column_text(stmt, 0);
        if (script) db_exec(db, (const char *)script, 0, 0, 0);
    }
    db_finalize(stmt);
}

static void load_deleted_media(void *db) {
    if (!db || !db_exec || !db_prepare || !db_column_int64 || !db_finalize) return;
    db_exec(db, "CREATE TEMP TABLE IF NOT EXISTS \"ktp_deleted_media\"(\"sentAt\" INTEGER PRIMARY KEY, \"mtype\" INTEGER);", 0, 0, 0);
    void *stmt = 0;
    if (db_prepare(db, "SELECT \"sentAt\" FROM temp.\"ktp_deleted_media\" ORDER BY \"sentAt\" DESC LIMIT 300", -1, &stmt, 0) != 0 || !stmt) return;
    while (real_step(stmt) == 100) {
        long long sentAt = db_column_int64(stmt, 0);
        if (sentAt > 0) ktp_registerDeletedMediaTime(sentAt);
    }
    db_finalize(stmt);
}

static void arm(void *db) {
    if (!db) return;
    if (g_keep_deleted) {
        load_deleted_media(db);
        exec_trigger_builder(db, BUILD_TRIGGERS);
    }
    if (g_keep_edited) {
        exec_trigger_builder(db, BUILD_EDIT_TRIGGERS);
    }
}

// Run before every write to a message table, so the triggers are in place
// (a rolled back transaction would have removed them).
static int keep_step(void *stmt) {
    int is_msg_write = 0;
    int is_msg_update = 0;
    void *db = 0;
    if (stmt && !db_busy(stmt)) {
        const char *sql = db_sql(stmt);
        if (sql && (sql[0] == 'U' || sql[0] == 'I') && strstr(sql, "Message")) {
            db = db_handle(stmt);
            is_msg_write = 1;
            is_msg_update = (sql[0] == 'U');
            arm(db);
        }
    }
    int rc = real_step(stmt);
    if (g_keep_deleted && is_msg_write && is_msg_update && db && (rc == 100 || rc == 101)) {
        load_deleted_media(db);
    }
    return rc;
}

static int ends_with(const char *s, const char *suffix) {
    const char *hit = strstr(s, suffix);
    if (!hit) return 0;
    while (*suffix) { suffix++; hit++; }
    return *hit == 0;
}

// Swap every imported pointer to `from` in one image's pointer tables.
static int replace_pointers(const struct mh64 *mh, long slide, void *from, void *to) {
    int done = 0;
    const struct lcmd *lc = (const struct lcmd *)(mh + 1);
    for (unsigned int c = 0; c < mh->ncmds; c++, lc = (const struct lcmd *)((const char *)lc + lc->cmdsize)) {
        if (lc->cmd != 0x19) continue; // LC_SEGMENT_64
        const struct segcmd *seg = (const struct segcmd *)lc;
        const struct sect *sc = (const struct sect *)(seg + 1);
        int read_only = strcmp(seg->segname, "__DATA_CONST") == 0;
        if (!read_only && strcmp(seg->segname, "__DATA") != 0) continue;
        for (unsigned int k = 0; k < seg->nsects; k++, sc++) {
            if (strcmp(sc->sectname, "__got") != 0 && strcmp(sc->sectname, "__la_symbol_ptr") != 0) continue;
            void **slot = (void **)(sc->addr + slide);
            for (unsigned long i = 0; i < sc->size / sizeof(void *); i++) {
                if (slot[i] != from) continue;
                unsigned long page = (unsigned long)&slot[i] & ~0x3fffUL; // 16 KB pages
                if (vm_protect(mach_task_self_, page, 0x4000, 0, 0x1 | 0x2 | 0x10) != 0) continue; // RW, copy
                slot[i] = to;
                done++;
                if (read_only) vm_protect(mach_task_self_, page, 0x4000, 0, 0x1);
            }
        }
    }
    return done;
}

static void hook_sqlcipher(void) {
    // Take the originals from SQLCipher itself, never from the system SQLite.
    void *lib = 0;
    for (unsigned int i = 0; i < _dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && ends_with(name, "/SQLCipher.framework/SQLCipher")) {
            lib = dlopen(name, 0x1 | 0x10); // RTLD_LAZY | RTLD_NOLOAD
            break;
        }
    }
    if (!lib) return;
    real_step = (int (*)(void *))dlsym(lib, "sqlite3_step");
    *(void **)&db_sql = dlsym(lib, "sqlite3_sql");
    *(void **)&db_busy = dlsym(lib, "sqlite3_stmt_busy");
    *(void **)&db_handle = dlsym(lib, "sqlite3_db_handle");
    *(void **)&db_prepare = dlsym(lib, "sqlite3_prepare_v2");
    *(void **)&db_column_text = dlsym(lib, "sqlite3_column_text");
    *(void **)&db_column_int64 = dlsym(lib, "sqlite3_column_int64");
    *(void **)&db_finalize = dlsym(lib, "sqlite3_finalize");
    *(void **)&db_exec = dlsym(lib, "sqlite3_exec");
    if (!real_step || !db_sql || !db_busy || !db_handle || !db_prepare || !db_column_text || !db_column_int64 || !db_finalize || !db_exec) return;

    // Only the two modules that call SQLCipher: GRDB and the app itself.
    for (unsigned int i = 0; i < _dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        if (!ends_with(name, "/GRDB.framework/GRDB") && !ends_with(name, "/KakaoTalk.app/KakaoTalk")) continue;
        replace_pointers((const struct mh64 *)_dyld_get_image_header(i),
                                     _dyld_get_image_vmaddr_slide(i), (void *)real_step, (void *)keep_step);
    }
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

// Shows restored messages faded. The chat table lays out on every scroll and
// reload, so reused rows are brought back to full opacity here as well.
typedef void (*IMP)(void);
typedef struct objc_method *Method;
Method class_getInstanceMethod(Class c, SEL s);
IMP method_getImplementation(Method m);
const char *method_getTypeEncoding(Method m);
IMP class_replaceMethod(Class c, SEL s, IMP imp, const char *types);
const char *object_getClassName(id obj);

static void (*original_layout)(id table, SEL cmd);

static void layout_and_dim(id table, SEL cmd) {
    original_layout(table, cmd);
    ktp_styleDeletedChatTable(table);
}

static void dim_deleted(void) {
    Class table = objc_getClass("KakaoTalk.ChattingTableView");
    SEL layout = sel_registerName("layoutSubviews");
    Method m = table ? class_getInstanceMethod(table, layout) : 0;
    if (!m) return;
    original_layout = (void (*)(id, SEL))method_getImplementation(m);
    class_replaceMethod(table, layout, (IMP)layout_and_dim, method_getTypeEncoding(m));
}

__attribute__((constructor))
static void keep_deleted_init(void) {
    g_keep_deleted = setting("ktp_keep_deleted", 0);
    g_keep_edited = setting("ktp_keep_edited", 0);
    if (!g_keep_deleted && !g_keep_edited) return;
    hook_sqlcipher();
    if (g_keep_deleted) dim_deleted();
}
