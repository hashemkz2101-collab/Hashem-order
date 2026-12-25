// DLL آزمایشی بی‌ضرر: فقط یک تابع که عدد ثابت برمی‌گرداند، برای سنجش این‌که
// آیا بعد از حذف نام فایل از دیسک، ماژول بارگذاری‌شده هنوز درست اجرا می‌شود.
#include <windows.h>

extern "C" __declspec(dllexport) int Ping() { return 42; }

BOOL APIENTRY DllMain(HMODULE, DWORD, LPVOID) { return TRUE; }
