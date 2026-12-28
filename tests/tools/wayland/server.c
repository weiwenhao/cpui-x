// A compositor for tests, on libwayland-server: no screen. Checks the protocol, plays input, saves the surface as PPM.
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>
#include <time.h>
#include <wayland-server.h>
#include "xdg.h"
#include "deco.h"
#include "frac.h"
#include "view.h"
static struct wl_display *D; static struct wl_event_loop *L;
static struct wl_resource *surf,*buf,*cb,*xs,*top,*ptr,*kbd,*frac; static int scale120=120;
static uint32_t *shot; static int sw,sh,commits,damages,mapped,acked=0,sent=0,vw,vh; static long dmgpx; static double t0;
static double ms(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e3+t.tv_nsec/1e6;}
static uint32_t ser(){return wl_display_next_serial(D);}
static void nop_destroy(struct wl_client*c,struct wl_resource*r){wl_resource_destroy(r);}
static void save(const char*n){char p[200];sprintf(p,"%s.ppm",n);FILE*f=fopen(p,"wb");fprintf(f,"P6 %d %d 255\n",sw,sh);for(int i=0;i<sw*sh;i++){uint32_t v=shot[i];unsigned char b[3]={v>>16,v>>8,v};fwrite(b,3,1,f);}fclose(f);printf("%7.1f saved %s %dx%d commits %d damage-rects %d damaged-px %ld viewport %dx%d\n",ms()-t0,n,sw,sh,commits,damages,dmgpx,vw,vh);damages=0;dmgpx=0;}
static void s_attach(struct wl_client*c,struct wl_resource*r,struct wl_resource*b,int x,int y){buf=b;}
static int fx0=1e9,fy0,fx1,fy1; static struct{int x,y,w,h;}dr[64];static int dn;
static void s_damage(struct wl_client*c,struct wl_resource*r,int x,int y,int w,int h){}
static void s_damageb(struct wl_client*c,struct wl_resource*r,int x,int y,int w,int h){damages++;dmgpx+=(long)w*h;if(dn<64){dr[dn].x=x;dr[dn].y=y;dr[dn].w=w;dr[dn].h=h;dn++;}}
static void s_frame(struct wl_client*c,struct wl_resource*r,uint32_t id){cb=wl_resource_create(c,&wl_callback_interface,1,id);}
static void s_region(struct wl_client*c,struct wl_resource*r,struct wl_resource*g){}
static void s_i(struct wl_client*c,struct wl_resource*r,int v){}
static void configure(int w,int h){struct wl_array a;wl_array_init(&a);*(uint32_t*)wl_array_add(&a,4)=4;xdg_toplevel_send_configure(top,w,h,&a);sent=ser();xdg_surface_send_configure(xs,sent);wl_array_release(&a);}
static int tick(void*d){if(cb){wl_callback_send_done(cb,ms());wl_resource_destroy(cb);cb=0;}return 0;}
static struct wl_event_source*tt; static void script_start();
static void s_commit(struct wl_client*c,struct wl_resource*r){commits++;
 if(!mapped&&!buf){if(frac&&scale120!=120)wp_fractional_scale_v1_send_preferred_scale(frac,scale120);configure(0,0);return;}
 if(!buf)return;
 if(!acked){printf("ERROR buffer before ack\n");}
 struct wl_shm_buffer*b=wl_shm_buffer_get(buf);int w=wl_shm_buffer_get_width(b),h=wl_shm_buffer_get_height(b);
 int full=w!=sw||h!=sh; if(full){free(shot);shot=calloc(w*h,4);sw=w;sh=h;}
 wl_shm_buffer_begin_access(b);uint32_t*p=wl_shm_buffer_get_data(b);
 // Only what is told as damaged is taken over, so wrong damage shows in the picture.
 long wrong=0;
 for(int i=0;i<dn;i++)for(int y=dr[i].y;y<dr[i].y+dr[i].h;y++)for(int x=dr[i].x;x<dr[i].x+dr[i].w;x++)if(x>=0&&y>=0&&x<w&&y<h)shot[y*w+x]=p[y*w+x];
 for(int i=0;i<w*h;i++)if(shot[i]!=p[i])wrong++;
 if(wrong)printf("ERROR %ld changed pixels not in the damage\n",wrong);
 wl_shm_buffer_end_access(b);dn=0;wl_buffer_send_release(buf);buf=0;
 wl_event_source_timer_update(tt,16);
 if(!mapped){mapped=1;printf("%7.1f first frame %dx%d\n",ms()-t0,w,h);script_start();}}
static const struct wl_surface_interface SI={nop_destroy,s_attach,s_damage,s_frame,s_region,s_region,s_commit,s_i,s_i,s_damageb};
static void gone(struct wl_resource*r){surf=0;}
static void c_surface(struct wl_client*c,struct wl_resource*r,uint32_t id){surf=wl_resource_create(c,&wl_surface_interface,wl_resource_get_version(r),id);wl_resource_set_implementation(surf,&SI,0,gone);}
static const struct wl_compositor_interface CI={c_surface,0};
static void t_title(struct wl_client*c,struct wl_resource*r,const char*s){printf("title %s\n",s);}
static void t_appid(struct wl_client*c,struct wl_resource*r,const char*s){printf("app id %s\n",s);}
static void t_par(struct wl_client*c,struct wl_resource*r,struct wl_resource*p){}
static void t_menu(struct wl_client*c,struct wl_resource*r,struct wl_resource*s,uint32_t n,int x,int y){}
static void t_move(struct wl_client*c,struct wl_resource*r,struct wl_resource*s,uint32_t n){printf("move\n");}
static void t_rs(struct wl_client*c,struct wl_resource*r,struct wl_resource*s,uint32_t n,uint32_t e){}
static void t_max(struct wl_client*c,struct wl_resource*r,int w,int h){}
static void t0f(struct wl_client*c,struct wl_resource*r){}
static void t_fs(struct wl_client*c,struct wl_resource*r,struct wl_resource*o){}
static const struct xdg_toplevel_interface TI={nop_destroy,t_par,t_title,t_appid,t_menu,t_move,t_rs,t_max,t_max,t0f,t0f,t_fs,t0f,t0f};
static void x_top(struct wl_client*c,struct wl_resource*r,uint32_t id){top=wl_resource_create(c,&xdg_toplevel_interface,1,id);wl_resource_set_implementation(top,&TI,0,0);}
static void x_ack(struct wl_client*c,struct wl_resource*r,uint32_t s){acked=1;if((int)s!=sent)printf("ack %u of %d\n",s,sent);}
static void x_geo(struct wl_client*c,struct wl_resource*r,int x,int y,int w,int h){}
static const struct xdg_surface_interface XI={nop_destroy,x_top,0,x_geo,x_ack};
static void w_get(struct wl_client*c,struct wl_resource*r,uint32_t id,struct wl_resource*s){xs=wl_resource_create(c,&xdg_surface_interface,1,id);wl_resource_set_implementation(xs,&XI,0,0);}
static void w_pong(struct wl_client*c,struct wl_resource*r,uint32_t s){printf("pong\n");}
static const struct xdg_wm_base_interface WI={nop_destroy,0,w_get,w_pong};
static void d_mode(struct wl_client*c,struct wl_resource*r,uint32_t m){printf("decoration mode %u\n",m);zxdg_toplevel_decoration_v1_send_configure(r,m);}
static const struct zxdg_toplevel_decoration_v1_interface DDI={nop_destroy,d_mode,t0f};
static void d_get(struct wl_client*c,struct wl_resource*r,uint32_t id,struct wl_resource*t){struct wl_resource*n=wl_resource_create(c,&zxdg_toplevel_decoration_v1_interface,1,id);wl_resource_set_implementation(n,&DDI,0,0);}
static const struct zxdg_decoration_manager_v1_interface DI={nop_destroy,d_get};
static const struct wp_fractional_scale_v1_interface FSI={nop_destroy};
static void f_get(struct wl_client*c,struct wl_resource*r,uint32_t id,struct wl_resource*s){frac=wl_resource_create(c,&wp_fractional_scale_v1_interface,1,id);wl_resource_set_implementation(frac,&FSI,0,0);}
static const struct wp_fractional_scale_manager_v1_interface FI={nop_destroy,f_get};
static void v_src(struct wl_client*c,struct wl_resource*r,wl_fixed_t a,wl_fixed_t b,wl_fixed_t d,wl_fixed_t e){}
static void v_dst(struct wl_client*c,struct wl_resource*r,int w,int h){vw=w;vh=h;}
static const struct wp_viewport_interface VVI={nop_destroy,v_src,v_dst};
static void v_get(struct wl_client*c,struct wl_resource*r,uint32_t id,struct wl_resource*s){struct wl_resource*n=wl_resource_create(c,&wp_viewport_interface,1,id);wl_resource_set_implementation(n,&VVI,0,0);}
static const struct wp_viewporter_interface VI={nop_destroy,v_get};
static void p_cur(struct wl_client*c,struct wl_resource*r,uint32_t s,struct wl_resource*f,int x,int y){}
static const struct wl_pointer_interface PI={p_cur,nop_destroy};
static const struct wl_keyboard_interface KI={nop_destroy};
static void e_ptr(struct wl_client*c,struct wl_resource*r,uint32_t id){ptr=wl_resource_create(c,&wl_pointer_interface,wl_resource_get_version(r),id);wl_resource_set_implementation(ptr,&PI,0,0);}
static char*KM;
static void e_kbd(struct wl_client*c,struct wl_resource*r,uint32_t id){kbd=wl_resource_create(c,&wl_keyboard_interface,wl_resource_get_version(r),id);wl_resource_set_implementation(kbd,&KI,0,0);
 int n=strlen(KM)+1,fd=memfd_create("k",1);write(fd,KM,n);wl_keyboard_send_keymap(kbd,1,fd,n);close(fd);wl_keyboard_send_repeat_info(kbd,25,300);}
static const struct wl_seat_interface EI={e_ptr,e_kbd,0,nop_destroy};
#define B(n,I,imp) static void b_##n(struct wl_client*c,void*d,uint32_t v,uint32_t id){struct wl_resource*r=wl_resource_create(c,&I,v,id);wl_resource_set_implementation(r,&imp,0,0);
B(comp,wl_compositor_interface,CI)} B(wm,xdg_wm_base_interface,WI) xdg_wm_base_send_ping(r,7);} B(deco,zxdg_decoration_manager_v1_interface,DI)}
B(frac,wp_fractional_scale_manager_v1_interface,FI)} B(view,wp_viewporter_interface,VI)} B(seat,wl_seat_interface,EI) wl_seat_send_capabilities(r,3);}
static void fr(){wl_pointer_send_frame(ptr);}
static void mv(int x,int y){wl_pointer_send_motion(ptr,ms(),wl_fixed_from_int(x),wl_fixed_from_int(y));fr();}
static void bt(int s){wl_pointer_send_button(ptr,ser(),ms(),0x110,s);fr();}
static void key(int k){wl_keyboard_send_key(kbd,ser(),ms(),k,1);wl_keyboard_send_key(kbd,ser(),ms(),k,0);}
static void mods(int m){wl_keyboard_send_modifiers(kbd,ser(),m,0,0,0);}
static int step; static struct wl_event_source*st; static char**A;static int An;
static int run(void*d){ if(step>=An){wl_display_terminate(D);return 0;}
 char*a=A[step++];int wait=60,x,y; char n[100];
 if(sscanf(a,"enter,%d,%d",&x,&y)==2){wl_pointer_send_enter(ptr,ser(),surf,wl_fixed_from_int(x),wl_fixed_from_int(y));fr();}
 else if(sscanf(a,"move,%d,%d",&x,&y)==2)mv(x,y);
 else if(!strcmp(a,"click")){bt(1);bt(0);} else if(!strcmp(a,"down"))bt(1); else if(!strcmp(a,"up"))bt(0);
 else if(!strcmp(a,"focus")){struct wl_array k;wl_array_init(&k);wl_keyboard_send_enter(kbd,ser(),surf,&k);mods(0);}
 else if(sscanf(a,"key,%d",&x)==1)key(x);
 else if(sscanf(a,"hold,%d,%d",&x,&y)==2){wl_keyboard_send_key(kbd,ser(),ms(),x,1);wait=y;}
 else if(sscanf(a,"release,%d",&x)==1)wl_keyboard_send_key(kbd,ser(),ms(),x,0);
 else if(sscanf(a,"mods,%d",&x)==1)mods(x);
 else if(sscanf(a,"wheel,%d",&x)==1){wl_pointer_send_axis_source(ptr,0);wl_pointer_send_axis_discrete(ptr,0,x);wl_pointer_send_axis(ptr,ms(),0,wl_fixed_from_int(15*x));fr();}
 else if(sscanf(a,"size,%d,%d",&x,&y)==2)configure(x,y);
 else if(sscanf(a,"wait,%d",&x)==1)wait=x;
 else if(sscanf(a,"save,%90s",n)==1){save(n);wait=1;}
 else if(!strcmp(a,"close")){xdg_toplevel_send_close(top);wait=300;}
 else printf("?? %s\n",a);
 wl_event_source_timer_update(st,wait);return 0;}
static void script_start(){wl_event_source_timer_update(st,100);}
static void client_gone(struct wl_listener*l,void*d){printf("%7.1f client gone\n",ms()-t0);wl_display_terminate(D);}
static struct wl_listener gl={.notify=client_gone};
static void client_new(struct wl_listener*l,void*d){t0=ms();printf("client connected\n");wl_client_add_destroy_listener(d,&gl);}
static struct wl_listener nl={.notify=client_new};
int main(int c,char**v){setvbuf(stdout,0,_IOLBF,0);if(getenv("SCALE"))scale120=atoi(getenv("SCALE"));
 FILE*f=fopen(getenv("KEYMAP"),"rb");KM=calloc(1,1<<20);fread(KM,1,(1<<20)-1,f);fclose(f);
 D=wl_display_create();L=wl_display_get_event_loop(D);if(wl_display_add_socket(D,v[1]))return 1;A=v+2;An=c-2;
 wl_display_init_shm(D);wl_global_create(D,&wl_compositor_interface,4,0,b_comp);wl_global_create(D,&xdg_wm_base_interface,1,0,b_wm);wl_global_create(D,&wl_seat_interface,5,0,b_seat);
 if(!getenv("BARE")){wl_global_create(D,&zxdg_decoration_manager_v1_interface,1,0,b_deco);wl_global_create(D,&wp_fractional_scale_manager_v1_interface,1,0,b_frac);wl_global_create(D,&wp_viewporter_interface,1,0,b_view);}
 st=wl_event_loop_add_timer(L,run,0);tt=wl_event_loop_add_timer(L,tick,0);wl_display_add_client_created_listener(D,&nl);
 alarm(20);wl_display_run(D);wl_display_destroy_clients(D);return 0;}
