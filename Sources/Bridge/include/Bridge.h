#include <stdbool.h>
bool unregisterStop(void);
bool hasDisplayAPI(void);
bool registerStop(void (*callback)(void));
#include <stdint.h>
uint32_t createDesktop(uint32_t w, uint32_t h);
bool controllerIsParent(void);
