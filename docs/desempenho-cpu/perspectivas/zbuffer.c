/* Geometry comparison only: positive-Z perspective, near clipping, subpixel coverage, reciprocal-Z/colour interpolation. */
#include <stdint.h>
#include <math.h>
#include <string.h>
typedef struct {float x,y,z,r,g,b;} V;
static inline V mix(V a,V b,float f){V p={a.x+(b.x-a.x)*f,a.y+(b.y-a.y)*f,a.z+(b.z-a.z)*f,a.r+(b.r-a.r)*f,a.g+(b.g-a.g)*f,a.b+(b.b-a.b)*f};return p;}
static void tri(V a,V b,V c,float *depth,uint8_t *im,int w,int h,float focal){
 V p[3]={a,b,c};float x[3],y[3],iz[3];
 for(int i=0;i<3;i++){iz[i]=1.f/p[i].z;x[i]=w*.5f+p[i].x*focal*iz[i];y[i]=h*.5f-p[i].y*focal*iz[i];}
 float den=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2]);if(fabsf(den)<1.e-7f)return;
 int x0=fmaxf(0.f,floorf(fminf(x[0],fminf(x[1],x[2])))),x1=fminf(w-1,ceilf(fmaxf(x[0],fmaxf(x[1],x[2]))));
 int y0=fmaxf(0.f,floorf(fminf(y[0],fminf(y[1],y[2])))),y1=fminf(h-1,ceilf(fmaxf(y[0],fmaxf(y[1],y[2]))));
 float inv=1.f/den;
 for(int yy=y0;yy<=y1;yy++)for(int xx=x0;xx<=x1;xx++){float vx=xx+.5f-x[2],vy=yy+.5f-y[2];float u=((y[1]-y[2])*vx+(x[2]-x[1])*vy)*inv,v=((y[2]-y[0])*vx+(x[0]-x[2])*vy)*inv,t=1.f-u-v;if(u<0||v<0||t<0)continue;
 int o=yy*w+xx;float ia=u*iz[0],ib=v*iz[1],ic=t*iz[2],z=ia+ib+ic;if(z<depth[o])continue;depth[o]=z;float out[3]={(ia*a.r+ib*b.r+ic*c.r)/z,(ia*a.g+ib*b.g+ic*c.g)/z,(ia*a.b+ib*b.b+ic*c.b)/z};
 for(int j=0;j<3;j++)im[3*o+j]=(uint8_t)lrintf(fminf(255.f,fmaxf(0.f,out[j])));}
}
void draw(const V *v,const int32_t*inds,int count,float *depth,uint8_t* im,int w,int h,float focal){
 const float near=.15f;
 for(int k=0;k+2<count;k+=3){V src[3]={v[inds[k]],v[inds[k+1]],v[inds[k+2]]},dst[6];int n=0;
 for(int j=0;j<3;j++){V a=src[(j+2)%3],b=src[j];int ai=a.z>=near,bi=b.z>=near;if(ai!=bi)dst[n++]=mix(a,b,(near-a.z)/(b.z-a.z));if(bi)dst[n++]=b;}
 for(int j=1;j+1<n;j++)tri(dst[0],dst[j],dst[j+1],depth,im,w,h,focal);
 }
}
