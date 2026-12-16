// SPDX-License-Identifier: MIT
// A stand-in for the game and ps5debug, to try the loader on a PC.
// usage: fake_game [version|menu|dead|nostat]
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
static const char *mode = ""; static int writes;
struct call { const uint64_t *args; void *result; int32_t count; };
static uint32_t joaat(const char *s){uint32_t h=0;for(;*s;s++){h+=(uint8_t)*s;h+=h<<10;h^=h>>6;}h+=h<<3;h^=h>>11;return h+(h<<15);}
static void ped(struct call *c){ *(uint64_t*)c->result = 42; }
static void stat_(struct call *c){
    const uint32_t *id=(void*)c->args[0]; float *o=(void*)c->args[1];
    int good = id[0]==joaat("totalprogressmade")&&!id[1]&&id[2]==joaat("story000")&&c->count==2&&strcmp(mode,"nostat");
    if(good)*o=75.34f; *(uint64_t*)c->result=good;
}
struct tin{const char*(**t)(void*,int);}; struct txt{uint64_t p[3];struct tin*in;};
static const char*str(uint8_t*d,int at){struct txt*t=*(struct txt**)(d+at);return t->in->t[8](t->in,0);}
static void post(struct call *c){
    uint8_t *t=(void*)c->args[0]; uint8_t *k=*(uint8_t**)t,*par=*(uint8_t**)(k+32),*d=t+8;
    printf("GAME MESSAGE [%s] %s (%.0f s) kind %08x/%08x\n",str(d,0x28),str(d,0x18),*(float*)(d+4),*(uint32_t*)(k+24),*(uint32_t*)(par+24));
    fflush(stdout); *(uint64_t*)c->result=7;
}
static void hide_(struct call *c){ printf("GAME HIDES %llu %llu\n",(long long)c->args[0],(long long)c->args[1]); fflush(stdout); }
static void page(uint64_t a){ a&=~0xfffull; if(mmap((void*)a,0x1000,7,MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED_NOREPLACE,-1,0)==MAP_FAILED){perror("mmap");exit(9);} }
static void fn(uint64_t a,void*f){ page(a); uint8_t b[]={0x57,0xe8,0,0,0,0,0x5f,0x48,0xb8,0,0,0,0,0,0,0,0,0xff,0xe0}; int32_t r=0x401050-(int64_t)(a+6); memcpy(b+2,&r,4); memcpy(b+9,&f,8); memcpy((void*)a,b,sizeof b); }
static int rd(int s,void*p,size_t n){char*b=p;while(n){ssize_t k=read(s,b,n);if(k<=0)return 0;b+=k;n-=k;}return 1;}
static void st(int s,uint32_t v){ if(write(s,&v,4)!=4) exit(8); }
static void*serve(void*x){(void)x;int l=socket(AF_INET,SOCK_STREAM,0),one=1;setsockopt(l,SOL_SOCKET,SO_REUSEADDR,&one,4);
    struct sockaddr_in a={.sin_family=AF_INET,.sin_port=htons(7440),.sin_addr.s_addr=htonl(INADDR_LOOPBACK)}; if(bind(l,(void*)&a,sizeof a)){perror("bind");exit(7);} listen(l,1);
    int s=accept(l,0,0); uint32_t h[3]; uint8_t b[64]; const uint32_t OK=0x80000000u;
    while(rd(s,h,12)&&h[0]==0xFFAABBCC&&rd(s,b,h[2])){ uint64_t at=0;uint32_t n=0; memcpy(&at,b+4,8);memcpy(&n,b+12,4);
        if(h[1]==0xBDAA0002){st(s,OK);if(write(s,(void*)at,n)!=n)exit(6);}
        else if(h[1]==0xBDAA0003){char*t=malloc(n);st(s,OK);rd(s,t,n);memcpy((void*)at,t,n);free(t);writes++;st(s,OK);}
        else if(h[1]==0xBDAA0008)st(s,OK);
        else if(h[1]==0xBDAA000B){memcpy(&n,b+4,4);void*p=mmap(0,n,7,MAP_PRIVATE|MAP_ANONYMOUS|MAP_32BIT,-1,0);st(s,OK);if(write(s,&p,8)!=8)exit(5);}
    } uint8_t c=*(uint8_t*)0x707c1d1; int32_t r=*(int32_t*)0x707c1d2; printf("END writes %d, original call %s\n",writes,c==0xe8&&0x707c1d6+(int64_t)r==0x401050?"back":"NOT BACK"); fflush(stdout); usleep(200000); exit(0); }
static void*script(void*x){(void)x; for(;;usleep(3000)){ if(!strcmp(mode,"dead"))continue; uint64_t a[4]={0},r[4]={0}; struct call c={a,r,0}; ((void(*)(struct call*))0x707c1d0ull)(&c); if(r[0]!=42){printf("PLAYER BROKEN\n");exit(4);} } }
int main(int c,char**v){ if(c>1)mode=v[1]; page(0x401050); *(uint8_t*)0x401050=*(uint8_t*)0x401150=0xc3;
    fn(0x707c1d0,ped); fn(0x70bd830,stat_); fn(0x7153a10,post); fn(0x7152730,hide_);
    if(!strcmp(mode,"version"))*(uint8_t*)0x70bd831=0x90;
    if(!strcmp(mode,"menu"))*(int32_t*)0x707c1d2+=0x100;
    pthread_t t,u,w; pthread_create(&t,0,serve,0);pthread_create(&u,0,script,0);pthread_create(&w,0,script,0);pthread_join(t,0); }
