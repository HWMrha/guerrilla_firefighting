#include <stdio.h>
#include <time.h>
#include <unistd.h>
int main(void){
    for(;;){
        FILE *f = fopen("/run/demo/heartbeat", "w");
        if (f){ fprintf(f, "alive %ld\n", (long)time(NULL)); fclose(f); }
        sleep(5);
    }
    return 0;
}
