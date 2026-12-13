function varargout=fc_model_checks(action,varargin)
% State-flow definitions and outcome checks; no implicit simulation.
assert(nargin>=1,'FCEntry:ExplicitAction','fc_model_checks requires an explicit action.');
switch char(action)
 case 'care_transition_matrix',[varargout{1:nargout}]=care_transition_matrix(varargin{:});
 case 'timestep_audit',[varargout{1:nargout}]=timestep_audit(varargin{:});
 case 'summarize_care_events',[varargout{1:nargout}]=summarize_care_events(varargin{:});
 case 'fc_final_bulk_dictionary',[varargout{1:nargout}]=fc_final_bulk_dictionary(varargin{:});
 otherwise,error('FCEntry:Action','Unknown fc_model_checks action.');
end
end

function M=care_transition_matrix()
% Rows: SE,EU,EA,UR,AR,AF1,AF2,AH1,AH2,F1R,F2H3,F2F3,F3R,H1R,H2H3,H3R.
persistent flow
if isempty(flow)
 edges=[1,2;2,3;2,4;3,11;4,11;4,5;4,6;4,8;4,9;5,11;6,10;6,7;7,11;8,11;9,10;10,11];
 flow=zeros(16,11);
 for j=1:16,flow(j,edges(j,1))=-1;flow(j,edges(j,2))=1;end
end
M=flow;
end

function metrics=timestep_audit(X,events,Q,KH,KF,dt,p)
M=care_transition_matrix;flow=double(events(2:end,1:16));x=X(1:end-1,:);A=x(:,4);
assert(all(X>=0,'all')&&all(X==floor(X),'all')&&all(sum(X,2)==sum(X(1,:))));
assert(all(diff(X)==flow*M,'all'));
assert(all(flow*(-min(M,0))<=x,'all'));
assert(all(sum(X(:,8:10),2)<=KH)&&all(sum(X(:,5:7),2)<=KF));
C=double(events(2:end,19));B=sum(flow(:,6:9),2);J=double(events(2:end,17));
K=double(events(2:end,24));G=double(events(2:end,18));q=Q(2:end);
assert(all(B+J==C)&&all(C<=A)&&all(B+flow(:,5)<=A));
assert(all(K<=A-C)&&all(G==J+K));
assert(all(double(events(2:end,22))<=J)&&all(double(events(2:end,23))<=K));
assert(all(flow(:,5)==sum(double(events(2:end,22:23)),2)));
assert(all(q>=0&q<=1)&&all(abs(q(C>0)-B(C>0)./C(C>0))<1e-12));
has_remaining=(KH-sum(X(2:end,8:10),2)+KF-sum(X(2:end,5:7),2))>0;
assert(all(q(C==0)==double(has_remaining(C==0))));
assert(all(flow(q==1,5)==0)&&all(G(q==0)==A(q==0)));
H=sum(X(:,8:10),2);F=sum(X(:,5:7),2);
metrics=[any(H>=KH),sum(H(1:end-1)>=KH)*dt,sum(X(1,:))-X(end,1),...
 sum(flow(:,8)+flow(:,9)),sum(flow(:,11)),sum(flow(:,6)+flow(:,7)),...
 max(H),max(F),sum(A)*dt,sum(flow(:,5)),X(end,4),sum(J),sum(G)*dt,...
 sum(C),sum(double(events(:,20))),sum(H(1:end-1))*dt,sum(F(1:end-1))*dt,...
 sum(double(events(:,21)))*dt];
assert(sum(flow(:,3))+X(1,4)==sum(flow(:,5:9),'all')+X(end,4));
pr=-expm1(-dt/p(6));
metrics=[metrics,sum(A.*(1-q))*dt,sum(A.*(1-q))*pr,...
 sum(flow(:,5)-G*pr),sum(flow(:,5)-A.*(1-q)*pr),sum(B),...
 sum(double(events(:,22))),sum(double(events(:,23)))];
end

function metrics=summarize_care_events(X,events,Q,dt)
% Admissions count first A-to-facility entries; hospital admissions also include transfers.
ev=double(events);A=X(1:end-1,4);q=Q(2:end);
metrics=[sum(A)*dt,sum(ev(:,3)),sum(ev(:,6:9),'all'),...
 sum(ev(:,8:9),'all')+sum(ev(:,11)),sum(ev(:,5)),sum(ev(:,17)),...
 sum(ev(:,19)),sum(A.*q)/max(eps,sum(A)),sum(ev(:,22)),sum(ev(:,23))];
assert(X(1,4)+metrics(2)==X(end,4)+metrics(3)+metrics(5));
end

%% S4.3 Summarize and plot results

function dictionary=fc_final_bulk_dictionary()
% Column definitions copied from the final timestep_audit/summarize_care_events.
metric={'hospital_full_ever','hospital_full_days','cumulative_infections','direct_hospital_admissions','ACS_to_hospital_transfers','first_ACS_admissions','peak_hospital_occupancy','peak_ACS_occupancy','A_person_days','A_to_R','terminal_A','rejected_admission_candidates','unserved_eligibility_person_days','admission_candidates','second_pass_ACS_admissions','hospital_bed_days','ACS_bed_days','any_unserved_time_days','A_weighted_inaccessibility_person_days','expected_A_to_R_inaccessible','A_to_R_minus_eligible_expectation','A_to_R_minus_weighted_expectation','first_facility_admissions','A_to_R_rejected_candidates','A_to_R_non_candidates'};
units={'indicator','days','persons','persons','persons','persons','persons','persons','person_days','persons','persons','persons','person_days','persons','persons','bed_days','bed_days','days','person_days','persons','persons','persons','persons','persons','persons'};
care={'A_person_days','cumulative_care_demand','first_facility_admissions','all_hospital_admissions_including_transfers','A_to_R','rejected_candidates','admission_candidates','A_weighted_mean_accessibility','A_to_R_rejected_candidates','A_to_R_non_candidates'};
cu={'person_days','persons','persons','persons','persons','persons','persons','proportion','persons','persons'};
dictionary=struct('metrics',table((1:25)',string(metric(:)),string(units(:)),'VariableNames',{'column','name','unit'}),'care',table((1:10)',string(care(:)),string(cu(:)),'VariableNames',{'column','name','unit'}),...
 'states',{{'S','E','U','A','F_mild','F_presevere','F_severe','H_mild','H_presevere','H_severe','R'}},...
 'event_columns',{{'S_to_E','E_to_U','E_to_A','U_to_R','A_to_R','A_to_F_mild','A_to_F_presevere','A_to_H_mild','A_to_H_presevere','F_mild_to_R','F_presevere_to_H_severe','F_presevere_to_F_severe','F_severe_to_R','H_mild_to_R','H_presevere_to_H_severe','H_severe_to_R','rejected_candidates','eligible_unserved_A','admission_candidates','second_pass_F_admissions','any_eligible_unserved_A','resolved_rejected_candidates','resolved_non_candidates','eligible_non_candidates','released_and_initial_free_beds'}},...
 'daily_raw_columns',{{'S_at_day_boundary','H_occupancy_at_day_boundary','new_daily_care_demand','new_daily_first_facility_admissions'}},...
 'array_axes','replicate_metrics[replicate,metric,scenario]; replicate_care_metrics[replicate,care,scenario]; daily_raw[day,field,replicate,daily_index]; native Xall/Eall[time,state_or_event,replicate]; Qall[time,replicate]');
end
