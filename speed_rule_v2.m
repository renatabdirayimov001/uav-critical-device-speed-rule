function speed_rule_v2(part, nMC)
% SPEED_RULE_V2  Critical-device speed rule with an energy guard, second version of the simulations.
%   speed_rule_v2            everything, then one file v2_all_results.mat (repeat until ALL DONE appears)
%   speed_rule_v2('all',1)   quick check of everything (folders check_*)
% New: energy for accelerating (mass p.m) in the UAV model and in the guard, full energy/service curves for
% every method, max-min time allocation after You and Zhang (2020), simple reserve guards, flights with
% permanent worst-case headwind, a scenario with shared capacity, blockage that changes between flights,
% shifted-map controls for all measured flights.
% Parts, realizations, seeds: train; main 300, 31001..; stress 200, 33001..; flights 200, 36001..;
%   spread 200, 37001..; sens 100, 32001..   Base MATLAB R2019b or later, no toolboxes.
% The part flights needs measured_flights.csv next to this file (not distributed) and is skipped without it.
if nargin < 1, part = 'all'; end
if strcmp(part,'all')
  P = {'train','main','stress','flights','spread','sens'}; nC = 69;
  if ~isfile(fullfile(pwd,'measured_flights.csv')), P(4) = []; nC = 57; fprintf('measured_flights.csv not found: part flights is skipped.\n'); end
  if nargin > 1, for i=1:numel(P), speed_rule_v2(P{i},nMC); end; fprintf('\nQUICK CHECK PASSED\n'); return; end
  global SR_T0 %#ok<TLEV>
  SR_T0 = tic;                       % MATLAB Online (basic) ends sessions after 15 min of computing: pause before that
  try, for i=1:numel(P), speed_rule_v2(P{i}); end
  catch e
    SR_T0 = []; if ~strcmp(e.identifier,'sr:pause'), rethrow(e); end
    k = numel(dir(fullfile(pwd,'v2_*','*.mat')))-numel(dir(fullfile(pwd,'v2_*','part_*.mat')));
    fprintf('\n--- PAUSE, everything is saved (file %d of %d). Type  speed_rule_v2  again to continue. ---\n',k,nC); return;
  end
  SR_T0 = [];
  B = struct(); d = dir(fullfile(pwd,'v2_*','*.mat'));
  for i=1:numel(d)
    if strncmp(d(i).name,'part_',5), continue; end
    f = fullfile(d(i).folder,d(i).name); try, L = load(f); catch, delete(f); error('Damaged file %s was removed. Run speed_rule_v2 again.',d(i).name); end
    if ~isfield(L,'R'), L.R = L.net; elseif isfield(L.R.p,'AB'), L.R.p = rmfield(L.R.p,'AB'); end
    B.(matlab.lang.makeValidName([d(i).folder(find(d(i).folder==filesep,1,'last')+1:end) '_' d(i).name(1:end-4)])) = L.R;
  end
  save(fullfile(pwd,'v2_all_results.mat'),'-struct','B'); fprintf('\nALL DONE. Send this file: v2_all_results.mat\n'); return;
end
check = nargin > 1; N0 = struct('train',6000,'main',300,'sens',100,'stress',200,'spread',200,'flights',200);
if ~check, nMC = N0.(part); end
out = ['v2_' part]; if check, out = ['check_' part]; end
if ~isfolder(fullfile(pwd,out)), mkdir(fullfile(pwd,out)); end
switch part
  case 'train', if check, nMC = 60; end; train_all(nMC,out,check);
  case 'main'
    S = {'Moderate','Dynamic','RandomOrder','Poor','Clustered','UrbanLoS','Contention','Lawnmower','Shared'};
    C = cellfun(@(s) {s,s,struct()},S,'UniformOutput',false); go(C,31000,nMC,'full',out,check);
  case 'sens'
    V = {'rt',[0 .3 .5 .8 1]; 'Dm',[10 20 30]; 'wmax',[0 2 4 6]; 'N',[50 100 150]; 'Hz',[3 6 9]; 'amax',[1 2 4]; 'm',[0 1 2.04 4]};
    C = {}; for i=1:size(V,1), for x=V{i,2}, C{end+1} = {sprintf('%s=%g',V{i,1},x),'RandomOrder',struct(V{i,1},x)}; end; end %#ok<AGROW>
    go(C,32000,nMC,'rule',out,check);
  case 'stress'                     % battery = factor x smallest guaranteed energy of the route
    C = {}; for z={'Poor','RandomOrder','Lawnmower'}, for x=[1.02 1.1 1.25], C{end+1} = {sprintf('%s_x%g',z{1},x),z{1},struct('Ef',x)}; end; end %#ok<AGROW>
    go(C,33000,nMC,'guard',out,check);
  case 'spread'                     % regional path-loss differences scaled around their mean
    C = {}; for x=[0 .25 .5 .75 1], C{end+1} = {sprintf('spread=%g',x),'RandomOrder',struct('spread',x)}; end %#ok<AGROW>
    go(C,37000,nMC,'rule',out,check);
  case 'flights'                    % learn on two earlier measured flights, test on a later one; control_*: map shifted by half the route
    T = dlmread(fullfile(pwd,'measured_flights.csv')); lab = {'hours_NR_RSRP','hours_NR_SINR','hours_LTE_cell1','hours_LTE_cell2','months_NR_RSRP','months_NR_SINR'}; C = {};
    for c=1:6
      A = T(:,3*c-2:3*c); C{end+1} = {lab{c},'Trace',struct('nmis',3,'AB',A)}; %#ok<AGROW>
      A(:,1:2) = circshift(A(:,1:2),646); C{end+1} = {['control_' lab{c}],'Trace',struct('nmis',3,'AB',A)}; %#ok<AGROW>
    end
    go(C,36000,nMC,'rule',out,check);
end
end

function go(C,seed0,nMC,mode,out,check)
global SR_T0
full = strcmp(mode,'full'); nets = {}; d = 'v2_train'; if check && ~isfile(fullfile(d,'net_9.mat')), d = 'check_train'; end
for i=1:9, f=fullfile(pwd,d,sprintf('net_%d.mat',i)); if isfile(f), L=load(f); nets{end+1}=L.net; end; end %#ok<AGROW>
if ~check, assert(~full || numel(nets)==9,'Trained networks not found. Run speed_rule_v2(''train'') first.'); else, seed0=seed0+5e4; end
if full && isempty(nets), error('Trained networks not found.'); end
fid = fopen(fullfile(out,'results.csv'),'w');
fprintf(fid,'Case,Method,DSR,DSR_ci95,Complete,Success,Energy_kJ,Energy_ci95,Time_s,WorstQ,EnergyGap_pct,Gap_lo,Gap_hi\n');
for c=1:numel(C)
  f = fullfile(pwd,out,[strrep(C{c}{1},'=','_') '.mat']);
  new=false; R=[]; if isfile(f), try, L=load(f); R=L.R; catch, R=[]; end; end   % a damaged file is recomputed
  n0=0; if ~isempty(R), n0=size(R.X,1); end; t0=tic;
  while n0<nMC
    n1=min(n0+25,nMC); Q=runset(C{c}{2},seed0+(n0+1:n1),params(C{c}{3}),mode,nets);
    if isempty(R), R=Q; else, R.X=[R.X; Q.X]; R.seeds=[R.seeds Q.seeds]; end
    save(f,'R'); n0=n1; fprintf('%s: %d of %d (%.0f s)\n',C{c}{1},n0,nMC,toc(t0)); new=true;
    if ~check && ~isempty(SR_T0) && toc(SR_T0)>660, fclose(fid); error('sr:pause','pause'); end
  end
  if new || check, report(R,C{c}{1},fid); else, fprintf('%s: already finished\n',C{c}{1}); end
end
fclose(fid);
end

% ===================== experiment ===================== %
function R = runset(scen,seeds,p,mode,nets)
% Columns of X: DSR, route completed, completed and DSR>=0.9, energy [kJ], time [s], DSR of the worst region, objective
vf = [6 7 7.5 8 9 10 11 12 13 14 16 p.vEE]; nf = numel(vf); Q = p.nmis; vc = [3 4 5 6.5 8 9.5 11]; rh = [30 60 120 240 480]; vb = [8 9 10 12 14 16];
nm = @(f,x) arrayfun(@(v) sprintf(f,v),x,'UniformOutput',false); names = nm('FS-%.1f',vf);
switch mode
  case 'full',  names = [names nm('Rule-M%d',1:Q) nm('Rule-vc%g',vc) nm('Rule1-vc%g',vc) {'Rule-map','Plan-M1'} nm('Plan-r%d',rh) nm('Stat-r%d',rh) nm('MaxMin-T%g',vb) nm('DRL-%d',1:numel(nets))];
  case 'rule',  names = [names nm('Rule-M%d',1:Q) {'Plan-r120'}];
  case 'guard', names = [names {'Rule-robust','Rule-nominal','Rule-none','Rule-res10','Rule-res20','Rule-res30','Plan-robust'}]; names = [names strcat(names,'-headwind')];
end
X = nan(numel(seeds),numel(names),7); id = @(s) find(strcmp(names,s)); Pl = struct('kind','plan','guard',2); Ru = struct('kind','rule','guard',2);
for r=1:numel(seeds)
  sd = seeds(r); w = make_world(sd,scen,p); wq = mission(w,sd,99,p); z = struct('n',zeros(p.N,p.K),'y',zeros(p.N,p.K));
  if isfield(p,'Ef'), p.Emax = p.Ef*w.G{2}(round((p.v0-p.vmin)/.05)+1,1); full = p; full.Emax = 40e3; else, full = p; end   % maps are learned with a full battery
  h = z;                                                    % map learned by the rule's own flights
  for q=1:Q
    if ~strcmp(mode,'guard'), X(r,id(sprintf('Rule-M%d',q)),:) = fly(wq,Ru,p,h); end
    if q<Q, [~,h] = fly(mission(w,sd,q,p),Ru,full,h); end
  end
  g = z; for q=1:Q-1, [~,g] = fly(mission(w,sd,q,p),Pl,full,g); end          % map learned by the plan's own flights
  if strcmp(mode,'guard')
    for hw=0:1
      ww = wq; e = ''; if hw, ww.wind(:) = -p.wmax; e = '-headwind'; end
      for m=1:nf, X(r,id([names{m} e]),:) = fly(ww,struct('kind','fixed','guard',0,'v',vf(m)),p,z); end
      a = {'Rule-robust','Rule-nominal','Rule-none','Rule-res10','Rule-res20','Rule-res30'}; b = [2 1 0 3 3 3]; c = [0 0 0 .1 .2 .3];
      for i=1:6, X(r,id([a{i} e]),:) = fly(ww,struct('kind','rule','guard',b(i),'res',c(i)),p,h); end
      X(r,id(['Plan-robust' e]),:) = fly(ww,Pl,p,g);
    end
    continue
  end
  for m=1:nf, X(r,m,:) = fly(wq,struct('kind','fixed','guard',0,'v',vf(m)),p,z); end
  X(r,id('Plan-r120'),:) = fly(wq,Pl,p,g);
  if strcmp(mode,'full')
    for x=vc, o = p; o.vc = x; X(r,id(sprintf('Rule-vc%g',x)),:) = fly(wq,Ru,o,h); X(r,id(sprintf('Rule1-vc%g',x)),:) = fly(wq,Ru,o,z); end
    H = struct('n',1e6*ones(p.N,p.K),'y',1e6*chan_stat(wq,p,2)); X(r,id('Rule-map'),:) = fly(wq,Ru,p,H);
    X(r,id('Plan-M1'),:) = fly(wq,Pl,p,z); ps = chan_stat(wq,p,1);
    for x=rh, o = p; o.rho = x; if x~=120, X(r,id(sprintf('Plan-r%d',x)),:) = fly(wq,Pl,o,g); end; X(r,id(sprintf('Stat-r%d',x)),:) = fly(wq,struct('kind','stat','guard',2,'ps',ps),o,z); end
    for x=vb, X(r,id(sprintf('MaxMin-T%g',x)),:) = fly(wq,struct('kind','maxmin','guard',2,'ps',ps,'T',p.L/x),p,z); end
    for i=1:numel(nets), X(r,id(sprintf('DRL-%d',i)),:) = fly(wq,struct('kind','drl','guard',2,'net',nets{i},'eps',0),p,h); end
  end
end
R = struct('X',X,'names',{names},'nf',nf,'seeds',seeds,'scen',scen,'p',p);
end

function report(R,tag,fid)
X = R.X; n = size(X,1);
fprintf('\n== %s ==\n%-16s %13s %7s %7s %7s %7s %8s   %s\n',tag,'Method','DSR%','Compl%','Succ%','E kJ','T s','WorstQ%','energy vs constant speed at equal DSR [95% CI]');
for m=1:numel(R.names)
  A = reshape(X(:,m,:),n,[]); if any(isnan(A(:,1))), continue; end
  mu = mean(A,1); ci = 1.96*std(A,0,1)/sqrt(n); g = nan(1,3); t = '';
  if m>R.nf, g = gap(X,m,R.nf); if isnan(g(1)), t='DSR above every safe constant speed'; else, t=sprintf('%+6.1f %% [%+.1f, %+.1f]',g); end; end
  fprintf('%-16s %6.1f +-%4.1f %7.1f %7.1f %7.2f %7.1f %8.1f   %s\n',R.names{m},100*mu(1),100*ci(1),100*mu(2),100*mu(3),mu(4),mu(5),100*mu(6),t);
  fprintf(fid,'%s,%s,%.5f,%.5f,%.5f,%.5f,%.4f,%.4f,%.3f,%.5f,%.2f,%.2f,%.2f\n',tag,R.names{m},mu(1),ci(1),mu(2),mu(3),mu(4),ci(4),mu(5),mu(6),g);
end
end

function g = gap(X,m,nf)
% Energy difference (%) to the constant-speed frontier at equal mean DSR, paired bootstrap.
n = size(X,1); B = 500; v = nan(B+1,1); rng(1,'twister');
for b=0:B
  if b==0, i=(1:n)'; else, i=ceil(n*rand(n,1)); end
  M = reshape(mean(X(i,:,:),1),size(X,2),[]); f = find(M(1:nf,2)>=.99); if isempty(f), continue; end
  [E,o]=sort(M(f,4)); D=cummax(M(f(o),1)); k=[true; diff(D)>1e-9]; D=D(k); E=E(k);
  if M(m,1)<=D(end) && numel(D)>1, e=interp1(D,E,max(M(m,1),D(1))); v(b+1)=100*(M(m,4)-e)/e; end
end
q = sort(v(~isnan(v))); if isnan(v(1)), g=nan(1,3); else, g=[v(1) q(max(1,round(.025*numel(q)))) q(round(.975*numel(q)))]; end
end

% ===================== parameters ===================== %
function p = params(ov)
p.N=100; p.L=2000; p.Ls=50; p.dx=5; p.W=200; p.H=70; p.Rc=150; p.rate=2; p.Q0=100; p.Dm=20; p.slots=32;
p.v0=10; p.vmin=3; p.vmax=20; p.Emax=40e3; p.m=2.04; p.cap=10; p.amax=2; p.vturn=6;       % acceleration [m/s^2], corner speed [m/s]
p.Pt=10; p.PN=-174+10*log10(1e6)+7; p.PL0=40; p.gth=10; p.beta=2; p.dcorr=50;   % PN = -107 dBm, the same as 2 MHz with a noise figure of 4 dB (IEEE 802.15.4)
p.wmax=4; p.wrho=0.8; p.rt=0.5; p.nmis=6;
p.kL=2; p.rho=120; p.nit=100; p.n0=6; p.m0=4; p.gh=0.9; p.mem=0.6;     % proposed plan and link map (plan baseline)
p.spread=1; p.vc=6.5; p.Hz=6; p.PDRtar=.9; p.Kr=6; p.Ke=4;
p.act=[4 6 8 10 12 14 16 18.3];                                       % DRL actions
if nargin>0, f=fieldnames(ov); for i=1:numel(f), p.(f{i})=ov.(f{i}); end; end
p.wmean=.625*p.wmax; p.wstd=.25*p.wmax; p.K=p.L/p.Ls;
p.vg=(p.vmin:.05:p.vmax)'; P=pprop(p.vg); [~,i]=min(P./p.vg); p.vEE=p.vg(i); p.E1=P*p.Ls./p.vg;
p.E2=max(pprop(p.vg+p.wmax),pprop(max(p.vg-p.wmax,0)))*p.Ls./p.vg;                                         % worst-case segment energy
[et,sg]=ndgrid(1.8:.1:3.6,2:6); p.pr=[et(:) sg(:)];                   % vague prior before the first packet
end

function P = pprop(v)          % Zeng, Xu, Zhang, IEEE TWC 2019
P = 79.86*(1+3*v.^2/120^2)+88.63*sqrt(sqrt(1+v.^4/(4*4.03^4))-v.^2/(2*4.03^2))+0.5*0.6*1.225*0.05*0.503*v.^3;
end

% ===================== world ===================== %
function w = make_world(seed,scen,p)
rng(seed,'twister'); J=p.L/p.dx+1; s=(0:J-1)*p.dx; cap=p.vmax*ones(1,p.K);
if strcmp(scen,'Lawnmower')          % three 500 m legs, two 250 m connectors, four corners
  c=[0 100;500 100;500 350;0 350;0 600;500 600]; b=[0 500 750 1250 1500 2000];
  w.px=interp1(b,c(:,1)',s); w.py=interp1(b,c(:,2)',s); w.x=500*rand(p.N,1); w.y=700*rand(p.N,1);
  k=[500 750 1250 1500]/p.Ls; cap([k k+1])=p.vturn;
else, w.px=s; w.py=p.W/2*ones(1,J); w.x=p.L*rand(p.N,1); w.y=p.W*rand(p.N,1);
end
perm=randperm(4); T=[2.0 2;2.7 4;3.3 6;2.3 3]; w.D=p.Dm*ones(p.N,1); w.aloha=false; w.shared=false; los=false;
w.sh=field(p,J); T(:,1)=mean(T(:,1))+p.spread*(T(:,1)-mean(T(:,1))); w.ch=T(perm,:);
switch scen
  case 'Moderate', w.ch=repmat([2.6 4],4,1);
  case 'Poor',     w.ch=repmat([3.2 6],4,1);
  case 'Dynamic',  w.ch=T;
  case 'UrbanLoS', w.ch=repmat([2.5 3],4,1); los=true;
  case 'Contention', w.aloha=true;
  case 'Shared', w.shared=true;
  case 'Clustered'
    cx=p.L*(.05+.9*rand(1,4)); a=ceil(4*rand(p.N,1)); in=rand(p.N,1)<.8; xc=reshape(cx(a),[],1)+80*randn(p.N,1);
    w.x(in)=min(max(xc(in),0),p.L); w.D=10+floor(21*rand(p.N,1));
end
w.d=sqrt((w.x-w.px).^2+(w.y-w.py).^2+p.H^2); w.in=w.d<=sqrt(p.Rc^2+p.H^2);
w.q=min(floor(s/(p.L/4))+1,4); w.ex=zeros(p.N,J); w.pl=[];
if los, w.pl=1./(1+9.61*exp(-.16*(asind(min(p.H./w.d,1))-9.61))); w.lf=field(p,J); end   % blockage is drawn per flight in mission()
if strcmp(scen,'Trace'), w.ch=[T(perm,1) std(p.AB(:))*ones(4,1)]; w.k0=floor(size(p.AB,1)*rand(p.N,1)); w.sh=trace(w,p,1); end
w.k1=(0:p.K-1)'*(p.Ls/p.dx)+(1:p.Ls/p.dx);                % grid points of each segment
w.len=zeros(p.N,p.K); w.dm=zeros(p.N,p.K);
for k=1:p.K, a=w.in(:,w.k1(k,:)); n=sum(a,2); w.len(:,k)=n*p.dx; w.dm(:,k)=sum(w.d(:,w.k1(k,:)).*a,2)./max(n,1); end
w.dm(w.len==0)=sqrt(p.Rc^2+p.H^2);
% speed limits and energy-to-go G{g}(:,k): least energy to fly segments k..K after speed v
w.cap=cap; for k=p.K-1:-1:1, w.cap(k)=min(w.cap(k),sqrt(w.cap(k+1)^2+2*p.amax*p.Ls)); end
nv=numel(p.vg); w.kin=max(p.vg'.^2-p.vg.^2,0)*p.m/2;   % kin(j,i): energy to accelerate from speed j to speed i, nothing is recovered
persistent key tab; kn=[p.amax p.m p.wmax w.cap];
if ~isequal(key,kn)                                         % the table depends on route, UAV and wind bound only
  t.lo=zeros(nv,1); t.hi=t.lo; t.kc=arrayfun(@(v) find(p.vg<=v+1e-9,1,'last'),w.cap); t.G=cell(1,2); E={p.E1,p.E2};
  for j=1:nv, t.lo(j)=find(p.vg>=sqrt(max(p.vg(j)^2-2*p.amax*p.Ls,p.vmin^2))-1e-9,1); t.hi(j)=find(p.vg<=min(sqrt(p.vg(j)^2+2*p.amax*p.Ls),p.vmax)+1e-9,1,'last'); end
  for g=1:2
    G=zeros(nv,p.K+1);
    for k=p.K:-1:1, c=E{g}+G(:,k+1); for j=1:nv, a=min(t.lo(j),t.kc(k)):min(t.hi(j),t.kc(k)); G(j,k)=min(c(a)'+w.kin(j,a)); end; end
    t.G{g}=G;
  end
  tab=t; key=kn;
end
w.lo=tab.lo; w.hi=tab.hi; w.kc=tab.kc; w.G=tab.G;
end

function f = field(p,J)        % Gudmundson field along the route, unit variance
r=exp(-p.dx/p.dcorr); e=randn(J,p.N); e(2:end,:)=e(2:end,:)*sqrt(1-r^2); f=filter(1,[1 -r],e)';
end

function w = mission(w,seed,q,p)   % new flight on the same route
rng(1e6+100*seed+q,'twister'); if isfield(w,'k0'), w.sh=trace(w,p,min(q,size(p.AB,2))); else, w.sh=p.rt*w.sh+sqrt(1-p.rt^2)*field(p,size(w.sh,2)); end
if ~isempty(w.pl), w.ex=20-19*(p.rt*w.lf+sqrt(1-p.rt^2)*field(p,size(w.sh,2))<sqrt(2)*erfinv(2*w.pl-1)); end
w.U=rand(p.N,1500); w.S=[]; if w.aloha, w.S=ceil(p.slots*rand(p.N,1500)); end
g=filter(sqrt(1-p.wrho^2),[1 -p.wrho],randn(p.K,1)); w.wind=max(-p.wmax,min(p.wmax,p.wmean*(2*rand-1)+p.wstd*g));
w.snr=p.Pt-p.PL0-10*w.ch(w.q,1)'.*log10(w.d)+w.ch(w.q,2)'.*w.sh-w.ex-p.PN;
end

function ps = chan_stat(w,p,mode)  % success probability per device and segment known before the flight
z=linspace(-2.5,2.5,21); pz=exp(-z.^2/2); pz=pz/sum(pz); ps=zeros(p.N,p.K); f=@(g) 1./(1+exp(-(g-p.gth)/p.beta));
for k=1:p.K
  j=w.k1(k,:); a=w.in(:,j); n=max(sum(a,2),1);
  if mode==2, ps(:,k)=sum(f(w.snr(:,j)).*a,2)./n;
  else
    ch=w.ch(w.q(j(1)),:); if mode==0, ch=[2.6 4]; end
    g=p.Pt-p.PL0-10*ch(1)*log10(w.dm(:,k))-p.PN; pl=1; o=[0 0];
    if mode==1 && ~isempty(w.pl), pl=mean(w.pl(:,j),2); o=[1 20]; end
    ps(:,k)=pl.*(f(g-o(1)+ch(2)*z)*pz')+(1-pl).*(f(g-o(2)+ch(2)*z)*pz');
  end
  if mode>0 && w.aloha, ps(:,k)=ps(:,k)*(1-1/p.slots)^max(sum(any(a,2))-1,0); end
end
end

% ===================== flight ===================== %
function [out,h,tr] = fly(w,c,p,h)
att=zeros(p.N,1); rx=att; E=p.Emax; t=0; tick=0; done=0; S=4; F=.5; lam=2*ones(p.N,1); mu=0; v=p.v0; tr=[]; so=[]; isd=strcmp(c.kind,'drl');
h.n=p.gh*h.n; h.y=p.gh*h.y; pdr=p.PDRtar; phi=0; obj=0; jv=round((v-p.vmin)/.05)+1;
for k=1:p.K
  % ---- speed of segment k ----
  ph=(S+1)/(S+F+2); if k==1, ph=NaN; end
  switch c.kind
    case 'fixed', vc=c.v;
    case 'old', vc=v; if k>1, vc=v-p.Kr*(p.PDRtar-pdr)+p.Ke*(1-E/p.Emax); if E-p.Ls*pprop(max(vc,p.vmin))/max(vc,p.vmin)<1.15*(p.K-k)*min(p.E1), vc=p.vEE; end; end
    case 'stat', [vc,lam,mu]=plan(w,rx,k,c.ps*share(w,rx,k,p),E,lam,mu,p);
    case 'maxmin', vc=maxmin(w,rx,k,c.ps*share(w,rx,k,p),c.T-t,p);
    otherwise
      ps=predict(w,h,rx,att,ph,p)*share(w,rx,k,p);
      if strcmp(c.kind,'plan'), [vc,lam,mu]=plan(w,rx,k,ps,E,lam,mu,p);
      elseif isd
        s=state(w,rx,k,ps,E,v,ph,jv,p); Q=mlp(c.net,s); [~,a]=max(Q); if rand<c.eps, a=ceil(numel(p.act)*rand); end; vc=p.act(a);
        if ~isempty(so), tr(end+1,:)=[so' ao rw s' 0]; end; so=s; ao=a; %#ok<AGROW>
      else, vc=rule(w,rx,k,ps,p); end
  end
  % ---- acceleration, corner and energy limits ----
  kc=w.kc(k); a=min(w.lo(jv),kc); b=min(w.hi(jv),kc); j=round((min(max(vc,p.vmin),p.vmax)-p.vmin)/.05)+1; j=min(max(j,a),b);
  if c.guard==3                      % simple reserve: calm-air energy of the rest at the best speed plus a fixed share
    [~,ib]=min(p.E1+w.kin(jv,:)'); ib=min(max(ib,a),b); if E-p.E1(j)-w.kin(jv,j)<(1+c.res)*(p.K-k)*min(p.E1), j=ib; end
  elseif c.guard>0
    if c.guard==1, need=p.E1+w.kin(jv,:)'+w.G{1}(:,k+1); else, need=p.E2+w.kin(jv,:)'+w.G{2}(:,k+1); end
    i=find(need(j:b)<=E+1e-9,1); if ~isempty(i), j=j+i-1; else, [~,i]=min(need(a:b)); j=a+i-1; end
  end
  ka=w.kin(jv,j); jv=j; v=p.vg(j); Ek=pprop(abs(v-w.wind(k)))*p.Ls/v+ka; if Ek>E+1e-6, rw=-5; break; end
  % ---- communication ----
  x0=(k-1)*p.Ls; t1=t+p.Ls/v; ntx=0; nrx=0;
  while tick/p.rate<t1-1e-12
    jj=round((x0+v*(tick/p.rate-t))/p.dx)+1; i=find(w.in(:,jj) & rx<p.Q0);
    if w.shared, i=i(rx(i)<w.D(i)); [~,o]=sort(att(i)); i=i(o(1:min(p.cap,numel(o)))); end   % p.cap packets per slot, least served first
    if ~isempty(i)
      att(i)=att(i)+1; u=i+(att(i)-1)*p.N; ok=w.U(u)<1./(1+exp(-(w.snr(i,jj)-p.gth)/p.beta));
      if ~isempty(w.S), sl=w.S(u); nc=accumarray(sl,1,[p.slots 1]); ok=ok & nc(sl)==1; end
      rx(i)=rx(i)+ok; ntx=ntx+numel(i); nrx=nrx+sum(ok); h.n(i,k)=h.n(i,k)+1; h.y(i,k)=h.y(i,k)+ok;
    end
    tick=tick+1;
  end
  t=t1; E=E-Ek; done=k; f=sum(min(rx,w.D)); rw=(p.rho*(f-phi)-Ek)/1e3; phi=f; obj=obj+rw; if ntx>0, pdr=nrx/ntx; else, pdr=p.PDRtar; end; S=p.mem*S+nrx; F=p.mem*F+ntx-nrx;
end
if isd && ~isempty(so), tr(end+1,:)=[so' ao rw so' 1]; end
sat=rx>=w.D; qd=min(floor(w.x/(p.L/4))+1,4); if max(w.y)>p.W+1, qd=min(floor(w.y/175)+1,4); end
wq=ones(1,4); for q=1:4, if any(qd==q), wq(q)=mean(sat(qd==q)); end; end
cm=done==p.K; out=[mean(sat) cm cm&&mean(sat)>=.9 (p.Emax-E)/1e3 t min(wq) obj];
end

function f = share(w,rx,k,p)      % share of the packet rate that each unmet device can get
f=1; if w.shared, f=min(1,p.cap/max(sum(w.len(rx<w.D,k))/p.Ls,1)); end
end

function v = maxmin(w,rx,k,ps,T,p)
% Max-min time allocation over the remaining segments for a time budget, after You and Zhang, IEEE TWC 2020 (fixed
% path, known statistics): maximize the smallest served share of the demands, multiplicative weights, first speed flown.
kk=k:p.K; i=find(rx<w.D & sum(w.len(:,kk),2)>0); lo=p.Ls./w.cap(kk)'; hi=p.Ls/p.vmin; v=p.vEE; if isempty(i), return; end
A=p.rate*w.len(i,kk)/p.Ls.*ps(i,kk)./w.D(i); b0=rx(i)./w.D(i); S=max(T-sum(lo),0); q=ones(numel(i),1)/numel(i); tb=0; n=60;
for it=1:n
  [~,o]=sort((q'*A)','descend'); x=lo; room=hi-lo(o); c=cumsum(room); x(o)=lo(o)+max(min(room,S-(c-room)),0);
  y=b0+A*x; q=q.*exp(-4/sqrt(it)*(min(y,2)-min(y))); q=q/sum(q); tb=tb+x(1)/n;
end
v=p.Ls/tb;
end

function ps = predict(w,h,rx,att,ph,p)
% Link map (counts of this and earlier missions) with a regional prior corrected by the own record.
persistent tab
if isnan(ph)
  if isempty(tab), z=linspace(-2.5,2.5,21); pz=exp(-z.^2/2); pz=pz/sum(pz); d=(70:171)'; tab=zeros(102,1);
    for i=1:size(p.pr,1), tab=tab+(1./(1+exp(-(p.Pt-p.PL0-10*p.pr(i,1)*log10(d)+p.pr(i,2)*z-p.PN-p.gth)/p.beta)))*pz'/size(p.pr,1); end; end
  p0=reshape(tab(min(max(round(w.dm)-69,1),102)),size(w.dm));
else, p0=ph; end
p0=(rx+p.n0*p0)./(att+p.n0); ps=(h.y+p.m0*p0)./(h.n+p.m0);
end

function [v,lam,mu] = plan(w,rx,k,ps,E,lam,mu,p)
% Convex plan over the remaining segments, dual subgradient; only its first speed is flown.
kk=k:p.K; need=w.D-rx; i=find(need>0 & sum(w.len(:,kk),2)>0); v=p.vEE; if isempty(i), return; end
A=p.rate*w.len(i,kk).*ps(i,kk); pm=sum(A,2)./max(p.rate*sum(w.len(i,kk),2),1e-9); q=need(i)+p.kL*sqrt(need(i).*(1-pm));
ug=1./p.vg; sc=p.rho/120; l=lam(i)*sc; ub=0; n=p.nit; Eg=repmat(p.E1,1,numel(kk)); Eg(p.vg>w.cap(kk)+1e-9)=1e9;
for it=1:n
  [~,j]=min((1+mu)*Eg-ug*(l'*A),[],1); u=ug(j(:)); st=1/sqrt(it+3);
  l=min(p.rho,max(0,l+.05*sc*st*(q-A*u))); mu=max(0,mu+st*3e-6*(sum(p.E1(j))-.95*E)); if it>n/2, ub=ub+u(1); end
end
lam(i)=l/sc; v=(n-floor(n/2))/ub;
end

function v = rule(w,rx,k,ps,p)
% Critical-device rule: over the next H segments every unmet device i in range allows a speed
% of at most (expected packets at 1 m/s)/(packets missing). Devices that would need less than
% vc are left out; the slowest remaining limit, or the energy-optimal speed, is flown.
kk=k:min(k+p.Hz-1,p.K); need=w.D-rx; i=need>0 & w.len(:,k)>0;
vr=p.rate*sum(w.len(i,kk).*ps(i,kk),2)./need(i); vr=vr(vr>=p.vc); v=min([vr; p.vEE]);
end

% ===================== DRL baseline ===================== %
function s = state(w,rx,k,ps,E,v,ph,jv,p)
need=max(w.D-rx,0); s=[(p.K-k+1)/p.K; max(min((E-w.G{2}(jv,k))/2e4,1.5),-1); v/20; w.cap(k)/20]; if isnan(ph), ph=.7; end; s(5,1)=ph;
W={k,k+1:k+3,k+4:k+8,k+9:p.K};
for a=1:4
  kk=W{a}(W{a}<=p.K); f=zeros(4,1);
  if ~isempty(kk), L=sum(w.len(:,kk),2); i=need>0 & L>0; if any(i), A=p.rate*sum(w.len(i,kk).*ps(i,kk),2); r=min(need(i)./max(A,1e-6),1); f=[sum(i)/40; mean(A./(p.rate*L(i))); mean(r)*5; max(r(r<.34 | r==min(r)))*3]; end; end
  s=[s; f]; %#ok<AGROW>
end
end

function [q,z1,z2] = mlp(n,s)
z1=max(n.W1*s+n.b1,0); z2=max(n.W2*z1+n.b2,0); q=n.W3*z2+n.b3;
end

function train_all(nEp,out,check)
rh=[60 60 60 120 120 120 240 240 240];          % reward per demanded packet [J]: three weights, three runs each
for r=1:9
  f=fullfile(pwd,out,sprintf('net_%d.mat',r)); if isfile(f), fprintf('run %d already trained\n',r); continue; end
  net=train(nEp,r,check,fullfile(pwd,out,sprintf('part_%d.mat',r)),rh(r)); net.rho=rh(r); save(f,'net');
end
end

function best = train(nEp,run,check,cf,rho)
global SR_T0
% Double DQN with replay, target network and Adam. Training seeds 1e5+, validation 9e4+.
S={'Moderate','Dynamic','RandomOrder','Poor','Clustered','UrbanLoS','Contention','Lawnmower','Shared'}; p=params(struct('rho',rho)); lc=[]; ns=21; na=numel(p.act); nh=64;
rng(run,'twister'); net=struct('W1',randn(nh,ns)*sqrt(2/ns),'b1',zeros(nh,1),'W2',randn(nh)*sqrt(2/nh),'b2',zeros(nh,1),'W3',randn(na,nh)*.1/sqrt(nh),'b3',zeros(na,1));
fn=fieldnames(net); m=net; for i=1:6, m.(fn{i})(:)=0; end; g2=m; tgt=net; cap=1e5; B=zeros(cap,2*ns+3); nb=0; pos=0; it=0; best=net; bs=-inf; nv=9*3; if check, nv=9; end
rs=rng; t0=tic; ev=max(floor(nEp/20),1); e0=0;
if isfile(cf), try, Z=load(cf); Z.lc; catch, delete(cf); end; end
if isfile(cf), Z=load(cf); net=Z.net; m=Z.m; g2=Z.g2; tgt=Z.tgt; B=Z.B; nb=Z.nb; pos=Z.pos; it=Z.it; best=Z.best; bs=Z.bs; rs=Z.rs; e0=Z.e; lc=Z.lc; fprintf('run %d resumes at episode %d\n',run,e0); end
for e=e0+1:nEp
  rng(rs); sc=S{ceil(9*rand)}; nq=floor(6*rand); vq=8+6*rand(1,6); lr=1e-3*(1-.9*e/nEp); ep=max(.05,1-e/(.5*nEp)); rs=rng;
  sd=1e5*run+e; w=make_world(sd,sc,p); h=struct('n',zeros(p.N,p.K),'y',zeros(p.N,p.K));
  for q=1:nq, [~,h]=fly(mission(w,sd,q,p),struct('kind','fixed','guard',0,'v',vq(q)),p,h); end
  [~,~,tr]=fly(mission(w,sd,99,p),struct('kind','drl','guard',2,'net',net,'eps',ep),p,h);
  for i=1:size(tr,1), pos=mod(pos,cap)+1; B(pos,:)=tr(i,:); end; nb=min(nb+size(tr,1),cap); rng(rs);
  if nb<1000, rs=rng; continue; end
  for u=1:20
    x=B(ceil(nb*rand(128,1)),:)'; s=x(1:ns,:); a=x(ns+1,:); s2=x(ns+3:2*ns+2,:); [~,a2]=max(mlp(net,s2)); qt=mlp(tgt,s2);
    y=x(ns+2,:)+(1-x(end,:)).*qt(a2+(0:127)*na); [q,z1,z2]=mlp(net,s); d=zeros(na,128); ix=a+(0:127)*na; d(ix)=max(min(q(ix)-y,1),-1)/128;
    e2=(net.W3'*d).*(z2>0); e1=(net.W2'*e2).*(z1>0); g=struct('W1',e1*s','b1',sum(e1,2),'W2',e2*z1','b2',sum(e2,2),'W3',d*z2','b3',sum(d,2)); it=it+1;
    for i=1:6, f=fn{i}; m.(f)=.9*m.(f)+.1*g.(f); g2.(f)=.999*g2.(f)+.001*g.(f).^2; net.(f)=net.(f)-lr*(m.(f)/(1-.9^it))./(sqrt(g2.(f)/(1-.999^it))+1e-8); tgt.(f)=.995*tgt.(f)+.005*net.(f); end
  end
  rs=rng;
  if mod(e,ev)==0 && e>=.3*nEp           % validation: value of the common objective
    J=0; for i=1:nv, sd=9e4+i; w=make_world(sd,S{mod(i-1,9)+1},p); h=struct('n',zeros(p.N,p.K),'y',zeros(p.N,p.K));
      for q=1:2*mod(ceil(i/9),3), [~,h]=fly(mission(w,sd,q,p),struct('kind','fixed','guard',0,'v',12),p,h); end
      [~,~,tr]=fly(mission(w,sd,99,p),struct('kind','drl','guard',2,'net',net,'eps',0),p,h); J=J+sum(tr(:,ns+2))/nv; end
    lc(end+1,:)=[e J]; if J>bs, bs=J; best=net; end; fprintf('run %d episode %d value %.2f best %.2f (%.0f s)\n',run,e,J,bs,toc(t0));
  end
  if mod(e,ev)==0, save(cf,'net','m','g2','tgt','B','nb','pos','it','best','bs','rs','e','lc'); if ~check && ~isempty(SR_T0) && toc(SR_T0)>660, error('sr:pause','pause'); end; end
end
best.curve=lc; delete(cf);
end

% ===================== measured residuals (AERPAW) ===================== %
function sh = trace(w,p,col)       % normalized measured residuals, one window per device
n = size(p.AB,1); k = mod(w.k0+(0:p.L/p.dx),n)+1; v = (p.AB(:,col)-mean(p.AB(:,col)))/std(p.AB(:)); sh = reshape(v(k),size(k));
end
