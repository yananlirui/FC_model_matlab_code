function [X,events,Q]=simulate_fc_model(t_range,y0,dt,H_cap,F_cap,Known_par)
% Unified eleven-state core: strict integer beds and current-step care accessibility.
% All events use step-start cohorts. Newly entered patients cannot move twice.
% q=B/C for admission candidates; C=0 uses remaining beds after allocation.
% This is a population approximation, not a record of individual waiting history.
validateattributes(Known_par, {'numeric'}, {'real','vector','numel',10,'finite'}, mfilename, 'Known_par');
if Known_par(1) < 0 || any(Known_par(2:3) < 0 | Known_par(2:3) > 1) || ...
        Known_par(4) < 0 || any(Known_par(5:10) <= 0)
    error('FCModel:InvalidParameters', 'R0 and k must be nonnegative, ps and pa in [0,1], and durations positive.');
end
validateattributes(dt, {'numeric'}, {'real','scalar','finite','positive'}, mfilename, 'dt');
validateattributes(t_range, {'numeric'}, {'real','vector','nonempty','finite'}, mfilename, 't_range');
if numel(t_range) > 1 && any(abs(diff(t_range)-dt) > 1e-10*max(1,abs(dt)))
    error('FCModel:InvalidTimeGrid', 't_range must increase uniformly in steps of dt.');
end
validateattributes(y0, {'numeric'}, {'real','vector','numel',11,'finite','nonnegative','integer'}, mfilename, 'y0');
if sum(y0) <= 0
    error('FCModel:InvalidPopulation', 'Initial total population must be positive.');
end
validateattributes(H_cap, {'numeric'}, {'real','scalar','finite','nonnegative'}, mfilename, 'H_cap');
validateattributes(F_cap, {'numeric'}, {'real','scalar','finite','nonnegative'}, mfilename, 'F_cap');
KH=ceil(H_cap);KF=ceil(F_cap);
assert(sum(y0(8:10))<=KH&&sum(y0(5:7))<=KF,'FCModel:InitialCapacity','Initial occupancy exceeds capacity.');
delta=1/Known_par(5);gamma=1/Known_par(6);phi=1/Known_par(7);beta=Known_par(1)/(Known_par(4)/delta+1/gamma);
pe=-expm1(-delta*dt);pr=-expm1(-gamma*dt);pa=-expm1(-phi*dt);
pm=-expm1(-dt/Known_par(8));pp=-expm1(-dt/Known_par(9));ph=-expm1(-dt/Known_par(10));
X=zeros(numel(t_range),11);X(1,:)=reshape(y0,1,[]);events=zeros(numel(t_range),25,'uint32');Q=nan(numel(t_range),1);
for j=2:numel(t_range)
 x=X(j-1,:);d=zeros(1,12);
 d(1)=binornd(x(1),-expm1(-beta*(Known_par(4)*x(2)+x(3)+x(4))/sum(x)*dt));
 z=mnrnd(x(2),[(1-Known_par(3))*pe,Known_par(3)*pe,1-pe]);d(2:3)=z(1:2);
 d(4)=binornd(x(3),pr);
 d(5)=binornd(x(5),pm);d(6)=binornd(x(6),pp);d(7)=binornd(x(7),ph);
 d(8)=binornd(x(8),pm);d(9)=binornd(x(9),pp);d(10)=binornd(x(10),ph);
 z=mnrnd(x(4),[(1-Known_par(2))*pa,Known_par(2)*pa,1-pa]);d(11:12)=z(1:2);
 [X(j,:),ev,Q(j)]=advance_care_states(x,d,KH,KF,pr);events(j,:)=uint32(ev);
 assert(all(ev(1:16)*(-min(fc_model_checks('care_transition_matrix'),0))<=x),'FCModel:RepeatedTransition','Outflows exceed step-start counts.');
end
end

function [next,ev,q]=advance_care_states(x,d,KH,KF,pr)
% d: SE,EU,EA,UR,F1R,F2progress,F3R,H1R,H2progress,H3R,Am,As.
assert(numel(x)==11&&numel(d)==12&&all(d>=0)&&all(d==floor(d)));
assert(sum(x(8:10))<=KH&&sum(x(5:7))<=KF);
assert(d(1)<=x(1)&&sum(d(2:3))<=x(2)&&d(4)<=x(3));
assert(all(d(5:10)<=x(5:10))&&sum(d(11:12))<=x(4));
freeH=KH-sum(x(8:10))+d(8)+d(10);
freeF=KF-sum(x(5:7))+d(5)+d(7);
candidates=d(11:12);
firstF=allocate_care_beds(candidates,freeF);remaining=candidates-firstF;
hospital=allocate_care_beds([d(6),remaining],freeH);
remaining=remaining-hospital(2:3);
secondF=allocate_care_beds(remaining,freeF-sum(firstF)+hospital(1));
rejected=remaining-secondF;
B=sum(firstF)+sum(secondF)+sum(hospital(2:3));C=sum(candidates);
leftH=freeH-sum(hospital);leftF=freeF-sum(firstF)+hospital(1)-sum(secondF);
[q,rd,rn,k]=resolve_unserved_cases(x(4),C,B,pr,leftH+leftF>0);
ev=zeros(1,25);ev(1:4)=d(1:4);ev(5)=rd+rn;ev(6:7)=firstF+secondF;
ev(8:9)=hospital(2:3);ev(10)=d(5);ev(11)=hospital(1);ev(12)=d(6)-hospital(1);
ev(13:16)=[d(7),d(8),d(9),d(10)];ev(17)=sum(rejected);
ev(18)=C-B+k;ev(19)=C;ev(20)=sum(secondF);ev(21)=ev(18)>0;
ev(22:25)=[rd,rn,k,freeH+freeF];
next=x+ev(1:16)*fc_model_checks('care_transition_matrix');
assert(all(next>=0)&&all(next==floor(next))&&sum(next)==sum(x));
assert(sum(next(8:10))<=KH&&sum(next(5:7))<=KF);
assert(B+ev(17)==C&&B+ev(5)<=x(4)&&ev(11)+ev(12)==d(6));
assert(ev(22)<=ev(17)&&ev(23)<=k&&ev(5)==ev(22)+ev(23));
end

function selected=allocate_care_beds(counts,slots)
% Uniform patient-level sampling without replacement, with no group priority.
assert(all(counts>=0)&&all(counts==floor(counts))&&slots>=0&&slots==floor(slots));
selected=zeros(size(counts));total=sum(counts);take=min(total,slots);
if take==0,return;end
if take==total,selected=counts;return;end
for j=1:numel(counts)-1
 if take==0,break;end
 if counts(j)==0,draw=0;elseif take==total,draw=counts(j);else,draw=hygernd(total,counts(j),take);end
 selected(j)=draw;total=total-counts(j);take=take-draw;
end
selected(end)=take;
assert(all(selected<=counts)&&sum(selected)==min(sum(counts),slots));
end

function [q,rd,rn,k]=resolve_unserved_cases(A,C,B,pr,has_bed)
% Within-step grouping, not chronological event times or persistent waiting identity.
assert(A>=C&&C>=B&&B>=0&&all([A,C,B]==floor([A,C,B]))&&pr>=0&&pr<=1);
if C>0,q=B/C;else,q=double(has_bed);end
denied=C-B;other=A-C;
if q==0,k=other;elseif q==1||other==0,k=0;else,k=binornd(other,1-q);end
if denied==0||pr==0,rd=0;elseif pr==1,rd=denied;else,rd=binornd(denied,pr);end
if k==0||pr==0,rn=0;elseif pr==1,rn=k;else,rn=binornd(k,pr);end
assert(rd<=denied&&rn<=k&&B+rd+rn<=A);
end
