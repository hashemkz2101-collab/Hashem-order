// PoC مستقل: آزمایش واقعی (نه فرضی) رفتار ویندوز برای
//   «نوشتن موقت -> LoadLibraryW -> حذف فوری -> آیا DLL هنوز کار می‌کند؟»
//
// استفاده:
//   poc.exe <share_delete|delete_on_close> <path-to-plaintext-dummy.dll>
//
// این برنامه خودش ابتدا dummy.dll را با XOR آزمایشی «رمزگذاری» می‌کند
// (برای شبیه‌سازی کامل مسیر: فایل رمزشده روی دیسک -> رمزگشایی در حافظه ->
// نوشتن موقت -> بارگذاری)، سپس مراحل را اجرا و هر نتیجه و کد خطای واقعی
// ویندوز را در stdout چاپ می‌کند. هیچ نتیجه‌ای فرض نمی‌شود؛ هرچه ویندوز
// واقعاً برگرداند همان چاپ می‌شود.

#include <windows.h>
#include <string>
#include <vector>
#include <cstdio>
#include <fstream>

static const unsigned char kTestKey = 0xA5; // فقط XOR آزمایشی، نه رمزنگاری واقعی

static std::vector<unsigned char> readAll(const std::wstring& path, bool& ok) {
    std::ifstream f(path, std::ios::binary | std::ios::ate);
    ok = f.good();
    if (!ok) return {};
    auto size = f.tellg();
    std::vector<unsigned char> buf(static_cast<size_t>(size));
    f.seekg(0);
    f.read(reinterpret_cast<char*>(buf.data()), size);
    return buf;
}

static void xorBuf(std::vector<unsigned char>& buf) {
    for (auto& b : buf) b ^= kTestKey;
}

static std::wstring tempPath(const wchar_t* suffix) {
    wchar_t dir[MAX_PATH];
    GetTempPathW(MAX_PATH, dir);
    wchar_t name[MAX_PATH];
    swprintf(name, MAX_PATH, L"%skodel_poc_%u_%s.dll", dir, GetTickCount(), suffix);
    return name;
}

static void report(const char* step, bool success, DWORD err) {
    printf("[%-28s] %s  (GetLastError=%lu)\n", step, success ? "OK" : "FAIL", err);
}

int wmain(int argc, wchar_t** argv) {
    if (argc < 3) {
        printf("usage: poc.exe <share_delete|delete_on_close> <plaintext-dummy.dll>\n");
        return 2;
    }
    std::wstring mode = argv[1];
    std::wstring plainPath = argv[2];
    bool deleteOnClose = (mode == L"delete_on_close");

    printf("=== حالت آزمایش: %ls ===\n", mode.c_str());

    // ۱) خواندن dummy.dll اصلی (ساخته‌شده در مرحلهٔ کامپایل) و «رمزگذاری» آزمایشی آن
    bool ok1;
    auto plain = readAll(plainPath, ok1);
    report("read plaintext dummy.dll", ok1, GetLastError());
    if (!ok1) return 1;

    auto enc = plain;
    xorBuf(enc); // رمزگذاری آزمایشی
    auto dec = enc;
    xorBuf(dec); // رمزگشایی آزمایشی (باید دقیقاً همان plain شود)
    bool roundTripOk = (dec == plain);
    printf("[%-28s] %s\n", "xor round-trip integrity", roundTripOk ? "OK" : "FAIL");

    // ۲) نوشتن فایل موقت با FILE_SHARE_DELETE از همان ابتدا
    std::wstring tmp = tempPath(mode.c_str());
    DWORD shareFlags = FILE_SHARE_READ | FILE_SHARE_DELETE;
    DWORD attrFlags = FILE_ATTRIBUTE_TEMPORARY | (deleteOnClose ? FILE_FLAG_DELETE_ON_CLOSE : 0);

    HANDLE hFile = CreateFileW(tmp.c_str(), GENERIC_WRITE, shareFlags, nullptr,
                                CREATE_ALWAYS, attrFlags, nullptr);
    bool createOk = (hFile != INVALID_HANDLE_VALUE);
    report("CreateFileW (write temp)", createOk, GetLastError());
    if (!createOk) return 1;

    DWORD written = 0;
    BOOL wOk = WriteFile(hFile, dec.data(), static_cast<DWORD>(dec.size()), &written, nullptr);
    report("WriteFile (decrypted bytes)", wOk && written == dec.size(), GetLastError());

    if (!deleteOnClose) {
        // در حالت share_delete، handle نوشتن را می‌بندیم اما بعداً جداگانه LoadLibraryW صدا می‌زنیم.
        CloseHandle(hFile);
    }

    // ۳) بارگذاری با LoadLibraryW
    HMODULE hMod = LoadLibraryW(tmp.c_str());
    bool loadOk = (hMod != nullptr);
    report("LoadLibraryW", loadOk, GetLastError());
    if (!loadOk) {
        if (deleteOnClose) CloseHandle(hFile);
        return 1;
    }

    // ۴) حذف فوری نام فایل (قبل از بستن ماژول)
    BOOL delOk = DeleteFileW(tmp.c_str());
    DWORD delErr = GetLastError();
    report("DeleteFileW (immediately after load)", delOk, delErr);

    // ۵) آیا هنوز روی دیسک/Explorer دیده می‌شود؟
    DWORD attrs = GetFileAttributesW(tmp.c_str());
    DWORD attrErr = GetLastError();
    bool goneFromListing = (attrs == INVALID_FILE_ATTRIBUTES && attrErr == ERROR_FILE_NOT_FOUND);
    printf("[%-28s] %s  (GetFileAttributesW err=%lu)\n", "name gone from directory",
           goneFromListing ? "YES" : "NO", attrErr);

    // ۶) آیا با همان مسیر دوباره قابل باز شدن است؟ (باید شکست بخورد چون نام حذف شده)
    HANDLE hReopen = CreateFileW(tmp.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr,
                                  OPEN_EXISTING, 0, nullptr);
    bool reopenFailed = (hReopen == INVALID_HANDLE_VALUE);
    report("re-open by path after delete (expect FAIL)", reopenFailed, GetLastError());
    if (hReopen != INVALID_HANDLE_VALUE) CloseHandle(hReopen);

    // ۷) آیا ماژول بارگذاری‌شده، با وجود حذف نام فایل، هنوز کاملاً کار می‌کند؟
    using PingFn = int (*)();
    auto ping = reinterpret_cast<PingFn>(GetProcAddress(hMod, "Ping"));
    bool callOk = false;
    int result = -1;
    if (ping) {
        result = ping();
        callOk = (result == 42);
    }
    printf("[%-28s] %s  (Ping() returned %d)\n", "call exported fn after delete",
           callOk ? "OK (module fully functional)" : "FAIL", result);

    FreeLibrary(hMod);
    if (deleteOnClose) CloseHandle(hFile); // در این حالت، بستن همین‌جا باعث حذف واقعی داده می‌شود

    printf("=== پایان آزمایش %ls ===\n\n", mode.c_str());
    printf("NOTE: این برنامه فقط لایهٔ API سیستم‌فایل ویندوز (نام فایل/دایرکتوری) را می‌سنجد.\n");
    printf("NOTE: بازیابی فارنزیک سکتورهای خام دیسک بعد از آزادسازی فضا نیازمند ابزار جداگانهٔ\n");
    printf("      سطح دیسک (خارج از این PoC و خارج از محیط CI) است و اینجا ادعا نمی‌شود.\n");
    return 0;
}
