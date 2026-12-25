% Test of the battery bound (run in Octave from this folder): 60 flights per route with a start energy of exactly
% G_1(v0) and the worst-case wind in every segment, then the same with 1 J less.
1;
s=fileread('../speed_rule_v2.m'); s=s(strfind(s,'function p = params(ov)')(1):end); a='ka=w.kin(jv,j); jv=j; v=p.vg(j);'; assert(~isempty(strfind(s,a)));
s=strrep(s,a,[a ' cc=[-p.wmax min(v,p.wmax)]; [~,qq]=max(pprop(abs(v-cc))); w.wind(k)=cc(qq);']); s=s(1:strfind(s,'function train_all')(1)-1);
f=[tempname '.m']; h=fopen(f,'w'); fputs(h,["1;\n" s]); fclose(h); source(f); delete(f); j0=141;
for sc={'Poor','Lawnmower'}, a=0; b=0;
  for sd=1:60, p=params(struct()); w=make_world(sd,sc{1},p); w=mission(w,sd,99,p); z=struct('n',zeros(p.N,p.K),'y',zeros(p.N,p.K)); c=struct('kind','rule','guard',2);
    p.Emax=w.G{2}(j0,1); o=fly(w,c,p,z); a=a+o(2); p.Emax=p.Emax-1; o=fly(w,c,p,z); b=b+o(2); end
  printf('%s: G_1 = %.3f kJ, %d/60 completed, with 1 J less %d/60\n',sc{1},w.G{2}(j0,1)/1e3,a,b);
end
