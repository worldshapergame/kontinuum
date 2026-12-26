// Throwaway measurement for the plan. Not game code.
// A planet (radius 6.4e6 m) whose relief goes on at every size. It is never stored: a 4x4x4-way tree
// is asked cell by cell. A ray stops at the first full cell that is no larger than a pixel there.
#include <cstdio>
#include <cstdint>
#include <cmath>
#include <vector>
#include <unordered_map>
#include <unordered_set>
#include <algorithm>
#include <cstdlib>
using namespace std; typedef double D; struct V{D x,y,z;};
static V operator+(V a,V b){return{a.x+b.x,a.y+b.y,a.z+b.z};} static V operator*(V a,D s){return{a.x*s,a.y*s,a.z*s};}
static D dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} static V norm(V a){return a*(1/sqrt(dot(a,a)));}
static V cross(V a,V b){return{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
const D R=6.4e6;
static inline float hsh(int64_t x,int64_t y,int64_t z,int o){uint64_t h=x*0x9E3779B97F4A7C15ull^y*0xC2B2AE3D27D4EB4Full^z*0x165667B19E3779F9ull^(uint64_t)o*0x27D4EB2F165667C5ull;h^=h>>29;h*=0xBF58476D1CE4E5B9ull;h^=h>>32;return (float)(h&0xFFFFFF)/8388608.f-1.f;}
static float noise(V p,int o){D fx=floor(p.x),fy=floor(p.y),fz=floor(p.z);int64_t X=fx,Y=fy,Z=fz;float u=p.x-fx,v=p.y-fy,w=p.z-fz;u=u*u*(3-2*u);v=v*v*(3-2*v);w=w*w*(3-2*w);
 float r=0;for(int i=0;i<8;i++){float a=(i&1?u:1-u)*(i&2?v:1-v)*(i&4?w:1-w);r+=a*hsh(X+(i&1),Y+(i>>1&1),Z+(i>>2&1),o);}return r;}
// relief: waves from 800 km down, each half as long; steepness about the same at every size
static D relief(V dir,D s,D&rest){D h=0,L=8e5;int o=0;V p=dir*R;while(L>s*2&&o<60){D a=L*0.012;if(L<2000)a=L*0.05;h+=a*noise(p*(1/L),o);L*=0.5;o++;}rest=(L<2000?L*0.05:L*0.012)*2;return h;}
// 0 empty 1 mixed 2 full
static int ask(V c,D s){D r=sqrt(dot(c,c));D d=r-R;D half=s*0.8661;if(d-half>2.5e4)return 0;if(d+half<-2.5e4)return 2;if(r<1)return 1;D rest;D h=relief(c*(1/r),s,rest);D m=half+rest;if(d-h>m)return 0;if(d-h<-m)return 2;return 1;}
struct Key{int l;int64_t x,y,z;bool operator==(const Key&o)const{return l==o.l&&x==o.x&&y==o.y&&z==o.z;}};
struct H{size_t operator()(const Key&k)const{uint64_t h=k.x*0x9E3779B97F4A7C15ull^k.y*0xC2B2AE3D27D4EB4Full^k.z*0x165667B19E3779F9ull^(uint64_t)k.l<<56;h^=h>>31;h*=0xBF58476D1CE4E5B9ull;return h^h>>29;}};
unordered_map<Key,uint64_t,H> nodes; unordered_set<Key,H> touched; 
static D sz(int l){return ldexp(1.0,2*l);} // level l: 4^l metres
static uint64_t mask(const Key&k){auto it=nodes.find(k);if(it!=nodes.end())return it->second;D c=sz(k.l-1);uint64_t m=0;for(int i=0;i<64;i++){V p{(k.x*4+(i&3)+.5)*c,(k.y*4+(i>>2&3)+.5)*c,(k.z*4+(i>>4)+.5)*c};if(ask(p,c))m|=1ull<<i;}nodes.emplace(k,m);return m;}
struct Hit{bool hit;D t;int steps,down;};
static Hit trace(V o,V d,D px,D t0,D tiles,bool rec){D t=t0;int steps=0,down=0;int top=14;Key last{99,0,0,0};
 while(steps<2000){V p=o+d*t;if(dot(p,p)>4*R*R*4&&dot(p,d)>0)return{false,1e30,steps,down};
  Key k{top,(int64_t)floor(p.x/sz(top)),(int64_t)floor(p.y/sz(top)),(int64_t)floor(p.z/sz(top))};
  // nodes shared with the step before are remembered, only new ones count as a descent
  D cell;int64_t cx,cy,cz;bool hit=false;D want=max(px*t,1e-6)*tiles;
  while(true){uint64_t m=mask(k);if(rec)touched.insert(k);if(!(last.l!=99&&last.l<=k.l&&(last.x>>(2*(k.l-last.l)))==k.x&&(last.y>>(2*(k.l-last.l)))==k.y&&(last.z>>(2*(k.l-last.l)))==k.z))down++;
   D c=sz(k.l-1);cx=floor(p.x/c);cy=floor(p.y/c);cz=floor(p.z/c);int i=(cx-k.x*4)|(cy-k.y*4)<<2|(cz-k.z*4)<<4;i&=63;
   bool in=m>>i&1; if(!in){ // empty: is the whole 2x2x2 empty?
     int b=i&~0b010101;uint64_t q=0x00330033ull<<b; if(!(m&q)){cell=2*c;cx>>=1;cy>>=1;cz>>=1;}else cell=c;break;}
   if(c<=want||2*c<=want){hit=true;break;} last=k;k=Key{k.l-1,cx,cy,cz};}
  if(hit)return{true,t,steps,down};
  last=k;steps++;D e=1e30;D q[3]={p.x,p.y,p.z},dd[3]={d.x,d.y,d.z};int64_t ci[3]={cx,cy,cz};for(int a=0;a<3;a++)if(fabs(dd[a])>1e-12){D b=(ci[a]+(dd[a]>0))*cell;e=min(e,(b-q[a])/dd[a]);}
  t+=max(e,0.0)+max(1e-9*max(1.0,t),1e-7*cell)+2e-9;}
 return{false,1e30,steps,down};}

int main(int n,char**v){int W=atoi(v[1]),HH=atoi(v[2]);int from=atoi(v[3]),to=atoi(v[4]);D px=2*tan(25*M_PI/180)/HH;V up=norm({0.3,0.8,0.52});D rest;
 D g=relief(up,1e-4,rest);V side=norm(cross(up,{0,0,1})),fw=cross(side,up);
 struct S{const char*n;D h,pitch,speed,turn;};S s[]={{"hand's length, slow",0.12,-70,0.2,0},{"standing, walking",1.7,-6,5,0},{"standing, turning 90 deg/s",1.7,-6,0,90},{"hill top, 30 m/s",100,-8,30,0},{"aeroplane, 250 m/s",1e4,-20,250,0},{"orbit 400 km, 7.8 km/s",4e5,-40,7800,0},{"planet from 20,000 km",2e7,-90,1e6,0}};
 for(int q=from;q<to;q++){auto&c=s[q];nodes.clear();unordered_set<Key,H> before;vector<D> dep(W*HH,-1);vector<D> st(W*HH,0);V O0,X0,Y0,Z0;
  D cold=0,warm=0,first=0,redo=0,wrong=0,hits=0,far=0;vector<int> cs;size_t cut=0,fresh=0;vector<D> d0(W*HH,1e30);
  for(int f=0;f<2;f++){touched.clear();V o=up*(R+g+c.h)+fw*(c.speed*f/120.0);{D r=sqrt(dot(o,o));D re;D gg=relief(o*(1/r),1e-4,re);if(c.h<1000)o=o*((R+(f?gg:g)+c.h)/r);}
   D a=c.pitch*M_PI/180,yaw=c.turn*f/120*M_PI/180;V F=fw*cos(yaw)+side*sin(yaw),SD=side*cos(yaw)+fw*(-sin(yaw));V z=F*cos(a)+up*sin(a),y=up*cos(a)+F*(-sin(a)),x=cross(z,y);
   if(f){ // carry the last picture's points over to the new eye
     fill(dep.begin(),dep.end(),-1);for(int j=0;j<HH;j++)for(int i=0;i<W;i++){D t=d0[j*W+i];V d=norm(Z0+X0*((i+.5-W*.5)*px)+Y0*(-(j+.5-HH*.5)*px));D tt=t>1e29?1e12:t;V p=O0+d*tt+o*-1;D zz=dot(p,z);if(zz<=0)continue;int I=floor(dot(p,x)/zz/px+W*.5),J=floor(-dot(p,y)/zz/px+HH*.5);if(I<0||J<0||I>=W||J>=HH)continue;D l=sqrt(dot(p,p));D&e=dep[J*W+I];if(e<0||l<e)e=l;}}
   for(int j=0;j<HH;j++)for(int i=0;i<W;i++){V d=norm(z+x*((i+.5-W*.5)*px)+y*(-(j+.5-HH*.5)*px));Hit h=trace(o,d,px,0,1,true);
     if(!f){d0[j*W+i]=h.hit?h.t:1e30;continue;}
     cold+=h.steps;hits+=h.hit;cs.push_back(h.steps);
     D m=1e30;int k=0;for(int b=-1;b<2;b++)for(int e=-1;e<2;e++){int I=i+e,J=j+b;if(I<0||J<0||I>=W||J>=HH)continue;D q=dep[J*W+I];if(q>0){m=min(m,q);k++;}}
     if(k<4){redo++;warm+=h.steps;continue;} D start=m*(1-3*px)-m*px;if(m>1e11){far++;if(h.hit)wrong++;continue;}
     Hit w=trace(o,d,px,max(0.0,start),1,false);warm+=w.steps;if(w.hit!=h.hit||(h.hit&&fabs(w.t-h.t)>0.03*h.t))wrong++;}
   if(!f){before=touched;cut=touched.size();O0=o;X0=x;Y0=y;Z0=z;}else for(auto&k:touched)if(!before.count(k))fresh++;}
  D N=(D)W*HH;sort(cs.begin(),cs.end());printf("%dx%d | %-27s | hit %3.0f%% | cold %6.1f (p99 %d) | warm %5.1f | no memory %4.1f%% | differs %.2f%% | nodes %zu = %.1f MB, per pixel %.2f | new/frame %zu\n",W,HH,c.n,100*hits/N,cold/N,cs[cs.size()*99/100],warm/N,100*redo/N,100*wrong/N,cut,cut*12/1048576.,cut/N,fresh);fflush(stdout);}
}
