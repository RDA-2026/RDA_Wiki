
declare 
	@username				varchar(256)
	,@sessionuserid			uniqueidentifier
	,@loginid				uniqueidentifier
	,@sessionid				uniqueidentifier

set 
	@username				=	'techsupport';

-- session user id: B1F0CC77-9EDB-42F6-8396-215129902927
select 
	top 1 
	@sessionuserid			=	id 
from 
	iso_core.t_user 
where 
	username = @username
;

-- login id: 6628FB07-F2D7-4A60-A00D-221E1B5C52A3
select 
	top 1 
	@loginid				=	id
from 
	iso_core.t_login 
where 
	userid = @sessionuserid
order by
	dt desc
;

-- session id: 888CF74A-814C-4477-BA5B-4E79DAE0596E
select 
	top 1 
	@sessionid				=	id
from 
	iso_core.t_session 
where 
	loginid = @loginid
;

select 
	@sessionuserid			as	'sessionuserid'
	,@sessionid				as	'sessionid'
;