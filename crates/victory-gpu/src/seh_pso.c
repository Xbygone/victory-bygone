#include <windows.h>
#include <excpt.h>
#include <stdint.h>

typedef int32_t (*victory_thunk_fn)(void *ctx);

int32_t victory_seh_call(victory_thunk_fn fn, void *ctx, uint32_t *out_code) {
    __try {
        *out_code = 0;
        return fn(ctx);
    } __except ((*out_code = (uint32_t)GetExceptionCode()), EXCEPTION_EXECUTE_HANDLER) {
        return (int32_t)0x80004005;
    }
}
