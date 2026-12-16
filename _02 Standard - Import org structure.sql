

/******************************************************************************************************************************************************
=======================================================================================================================================================
=======================================================================================================================================================
	Created By		: Ragchaa   
	Date			: 2022-11
	Function		: Insert level by ancid
	Report Name		: Insert Org Structure
	Modification History: 
-------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date		App Version		Modified By		Change Code		Reason for modification				Summary 
2022/11/11		v1.0.0			Munkh-erdene					Phola coal org structure import 				

=======================================================================================================================================================
=======================================================================================================================================================
*******************************************************************************************************************************************************/



declare 
	@sessionuserid					uniqueidentifier
	,@sessionid						uniqueidentifier
	,@languageid					uniqueidentifier	=	'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
	,@levelid						uniqueidentifier 
	,@ancid							uniqueidentifier 
	,@name							nvarchar(max)
	,@level_rv						nvarchar(25)
	,@translation_rv				nvarchar(25)
	,@translationid					uniqueidentifier
	,@ordernumber					int
	,@parent_id						uniqueidentifier	=	'E83C0BC4-0B86-402A-BAA9-8FD115C3DA9B'	-- Phola coal
;


select	 top 1
	@sessionuserid = u.id
	,@sessionid = s.id
from	
	iso_core.t_user					u 
inner join
	iso_core.t_user_account			ua					on		ua.userid					=	u.id 	and		ua.super					=	1
inner join
	iso_core.t_login				l					on		l.userid					=	u.id	
inner join
	iso_core.t_session				s					on		s.loginid					=	l.id
where	
	u.state_visible_id				=	'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
order by
	s.rv desc
;


drop table if exists #t_source_table

create table 
	#t_source_table
		(
			id int identity(1,1)
			,anc_id		uniqueidentifier
			,name	nvarchar(max)
		)
;

insert into 
	#t_source_table (anc_id, name)
values
	(@parent_id, 'Coal Processing')
	,(@parent_id, 'Security')
	,(@parent_id, 'Laboratory')

select * from #t_source_table
 
declare 
	@counter_source					int
	,@totalRecords_source			int
;

set 
	@counter_source					=	1

select 
	@totalRecords_source			= max(id) 
from 
	#t_source_table


while 
	@counter_source					<=	@totalRecords_source
begin 
	
	select 
		@ancid						=	anc_id
		,@Name						=	name 
	from 
		#t_source_table
	where 
		id							=	@counter_source
					
	exec 
		iso_core.LevelAdd
			@SessionUserId			=	@sessionuserid
			,@SessionId             =	@sessionid
			,@ProxyUserId           =	null   
			,@AncId                 =	@ancid
			,@OrderNumber           =	null
			,@Name                  =	@name
			,@languageid			=	@languageid
						
	set 
		@counter_source				=	@counter_source+1

end;

	



