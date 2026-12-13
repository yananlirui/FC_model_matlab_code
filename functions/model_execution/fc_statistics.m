function out=fc_statistics(action,varargin)
% Shared outcome statistics; all intervals are 95%.
% overload(states): Wilson Monte Carlo CI for a binary outcome.
% outcome_distribution(counts): descriptive outcome percentiles, NEVER a mean CI.
% infections is retired: use an explicit distribution or Bootstrap action.
% paired(B,I,B_ids,I_ids): Newcombe paired method 10 for mean(B)-mean(I).
% wilson_counts(k,n), paired_counts([n11,n10;n01,n00]): count-based validation.
% Pair IDs identify common parameter rows, not individual patients.
if strcmp(action,'policy'),out=fc_ci_policy();return;end
if strcmp(action,'continuous'),out=fc_continuous_bootstrap_ci(varargin{:});return;end
action=validatestring(action,{'overload','infections','outcome_distribution','paired','wilson_counts','paired_counts'});
switch action
    case 'overload'
        assert(isscalar(varargin),'FCStatistics:Arguments','Expected one binary vector.');
        x=validate_binary(varargin{1});out=wilson_summary(sum(x),numel(x));
    case 'infections'
        error('FCStatistics:AmbiguousLegacyAction',...
         'Retired ambiguous infections action. Use outcome_distribution for descriptive UI, or fc_continuous_bootstrap_ci for mean/effect CI.');
    case 'outcome_distribution'
        assert(isscalar(varargin),'FCStatistics:Arguments','Expected one infection-count vector.');
        validateattributes(varargin{1},{'numeric'},{'real','vector','nonempty','finite','nonnegative'},mfilename,'infections');
        x=double(varargin{1}(:));
        out=struct('estimate',mean(x),'ui',prctile(x,[2.5,97.5]),'N',numel(x),...
            'method','Mean and empirical 2.5/97.5 percentiles','interval_label','95% uncertainty interval');
    case 'paired'
        assert(numel(varargin)==4,'FCStatistics:Arguments','Expected two binary vectors and their parameter-row IDs.');
        b=validate_binary(varargin{1});i=validate_binary(varargin{2});n=numel(b);
        assert(numel(i)==n,'FCStatistics:PairCount','Paired vectors must have equal lengths.');
        ids1=validate_ids(varargin{3},n);ids2=validate_ids(varargin{4},n);
        assert(isequal(ids1,ids2),'FCStatistics:PairOrder','Parameter-row IDs must match in the same order.');
        table=[sum(b&i),sum(b&~i);sum(~b&i),sum(~b&~i)];
        out=newcombe_summary(table);out.pairing_checked=true;
    case 'wilson_counts'
        assert(numel(varargin)==2,'FCStatistics:Arguments','Expected event count and total count.');
        out=wilson_summary(varargin{1},varargin{2});
    case 'paired_counts'
        assert(isscalar(varargin),'FCStatistics:Arguments','Expected a 2-by-2 paired count table.');
        out=newcombe_summary(varargin{1});out.pairing_checked=false;
end
policy=fc_ci_policy();out.statistics_revision=policy.version;
if strcmp(action,'outcome_distribution')
 out.central_coverage=.95;out.interval_kind='outcome_distribution_uncertainty';
else,out.confidence_level=.95;out.interval_kind='monte_carlo_confidence';end
end

function x=validate_binary(x)
validateattributes(x,{'numeric','logical'},{'real','vector','nonempty','finite'},mfilename,'states');
assert(all(x==0|x==1),'FCStatistics:Binary','States must be binary; missing pairs are not dropped.');
x=logical(x(:));
end

function ids=validate_ids(ids,n)
validateattributes(ids,{'numeric'},{'real','vector','finite','integer','positive','numel',n},mfilename,'pair_ids');
ids=double(ids(:));assert(numel(unique(ids))==n,'FCStatistics:PairIDs','Parameter-row IDs must be unique.');
end

function out=wilson_summary(k,n)
validateattributes(n,{'numeric'},{'real','scalar','finite','integer','positive','<=',flintmax},mfilename,'n');
validateattributes(k,{'numeric'},{'real','scalar','finite','integer','nonnegative','<=',double(n)},mfilename,'k');
n=double(n);k=double(k);p=k/n;z=norminv(.975);den=1+z^2/n;
center=(p+z^2/(2*n))/den;half=z*sqrt(p*(1-p)/n+z^2/(4*n^2))/den;
ci=[max(0,center-half),min(1,center+half)];
if k==0,ci(1)=0;elseif k==n,ci(2)=1;end
out=struct('estimate',p,'ci',ci,'N',n,'events',k,'mcse',sqrt(p*(1-p)/n),...
    'method','Wilson score, no continuity correction','interval_label','95% Monte Carlo confidence interval');
end

function out=newcombe_summary(table)
% Newcombe 1998, paired method 10; rows B=1/0, columns I=1/0.
validateattributes(table,{'numeric'},{'real','finite','integer','nonnegative','size',[2,2]},mfilename,'paired_table');
table=double(table);a=table(1,1);b=table(1,2);c=table(2,1);d=table(2,2);n=sum(table,'all');
assert(n>0&&n<=flintmax,'FCStatistics:PairCount','A positive exactly representable pair count is required.');
s1=wilson_summary(a+b,n);s2=wilson_summary(a+c,n);p1=s1.estimate;p2=s2.estimate;delta=(b-c)/n;
den=sqrt((a+b)*(c+d)*(a+c)*(b+d));covariance=a*d-b*c;
if den==0
    phi=0;
elseif covariance>0
    phi=max(covariance-n/2,0)/den;
else
    phi=covariance/den;
end
assert(abs(phi)<=1+64*eps,'FCStatistics:Correlation','Invalid paired correlation.');
phi=max(-1,min(1,phi));
dl1=max(0,p1-s1.ci(1));du1=max(0,s1.ci(2)-p1);
dl2=max(0,p2-s2.ci(1));du2=max(0,s2.ci(2)-p2);
% Algebraically equivalent form avoids subtracting nearly equal square terms.
lower=delta-sqrt((dl1-du2)^2+2*(1-phi)*dl1*du2);
upper=delta+sqrt((du1-dl2)^2+2*(1-phi)*du1*dl2);
assert(lower>=-1-64*eps&&upper<=1+64*eps&&lower<=delta&&upper>=delta,...
    'FCStatistics:InvalidInterval','Invalid paired interval.');
ci=[max(-1,lower),min(1,upper)];
if n==1,mcse=0;else,mcse=sqrt(max(0,(b+c-(b-c)^2/n)/(n*(n-1))));end
out=struct('estimate',delta,'ci',ci,'N',n,'counts',table,'phi',phi,'mcse',mcse,...
    'baseline_probability',p1,'intervention_probability',p2,...
    'baseline_ci',s1.ci,'intervention_ci',s2.ci,...
    'method','Newcombe paired method 10; positive-phi continuity correction',...
    'interval_label','95% Monte Carlo confidence interval');
end


function p=fc_ci_policy()
% Single reporting policy; simulation configuration is intentionally separate.
p=struct('version','ci_policy_20261210_v2','confidence_level',.95,...
 'probability','Wilson score, no continuity correction',...
 'probability_difference','Newcombe paired method10; positive-phi correction',...
 'continuous','Percentile Bootstrap','bootstrap_replicates',10000,...
 'bootstrap_generator','mt19937ar','percentiles',[2.5 97.5],...
 'paired_ids_required',true,'outcome_UI_is_not_mean_CI',true);
end

function out=fc_continuous_bootstrap_ci(values,ids,weights,seed,denominator_weights)
% Explicit matched-row percentile Bootstrap. Never calls a propagation model.
% Columns are jointly resampled. IDs must be supplied for EVERY column.
% Linear contrast: mean(values*weights'). Relative: 100*(mean*weights')/(mean*denominator').
if nargin<5,denominator_weights=[];end
validateattributes(values,{'numeric'},{'2d','real','finite','nonempty'});
values=double(values);[N,K]=size(values);assert(N>=2,'FCBootstrap:SampleSize','At least two matched rows required.');
validateattributes(ids,{'numeric'},{'2d','real','finite','integer','positive','size',[N K]});
for k=1:K,assert(numel(unique(ids(:,k)))==N&&isequal(ids(:,1),ids(:,k)),...
 'FCBootstrap:Pairing','Each column must contain the same unique IDs in the same order.');end
validateattributes(weights,{'numeric'},{'real','finite','row','numel',K});
validateattributes(seed,{'numeric'},{'real','finite','scalar','integer','nonnegative','<=',2^32-1});
relative=~isempty(denominator_weights);
if relative,validateattributes(denominator_weights,{'numeric'},{'real','finite','row','numel',K});end
before=rng;policy=fc_ci_policy();B=policy.bootstrap_replicates;s=RandStream(policy.bootstrap_generator,'Seed',seed);means=mean(values,1);
if relative
 denominator=means*denominator_weights';assert(denominator>0,'FCBootstrap:ZeroDenominator','Relative contrast requires a positive baseline mean.');
 point=100*(means*weights')/denominator;
else,point=mean(values*weights');end
draws=zeros(B,1);
for first=1:100:B
 last=min(first+99,B);nb=last-first+1;j=randi(s,N,N,nb);bm=zeros(nb,K);
 for k=1:K,bm(:,k)=mean(reshape(values(j,k),N,nb),1)';end
 t=bm*weights';
 if relative
  den=bm*denominator_weights';assert(all(den>0),'FCBootstrap:ZeroBootstrapDenominator',...
   'A resampled denominator is not positive. No draws are discarded or replaced.');t=100*t./den;
 end
 draws(first:last)=t;
end
assert(isequal(before,rng),'FCBootstrap:GlobalRNG','Global model RNG was changed.');
out=struct('estimate',point,'ci',prctile(draws,[2.5 97.5]),'N',N,'B',B,...
 'seed',double(seed),'generator','mt19937ar','method','Percentile Bootstrap',...
 'confidence_level',.95,'interval_label','95% Monte Carlo confidence interval',...
 'paired',K>1,'column_means',means,'contrast_weights',weights,...
 'denominator_weights',denominator_weights,'bootstrap_estimates',draws,...
 'global_rng_unchanged',true,'statistics_revision',policy.version,'interval_kind','monte_carlo_confidence');
end
