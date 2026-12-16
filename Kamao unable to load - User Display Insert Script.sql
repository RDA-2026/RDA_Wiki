/*	--  User Resave Script
=================================================================================================================================================================
Created by						:	Clinton Edinberry
Event name						:	User Display Insert Script

Trigger type					:	Manual
Run script (Frequency)			:	Once-Off

Module instance					:
Function						:	Inserts User Display Information if LanguageId has been added
Operating parameters			:	
Date created					:	2022-10-11
Current application version		:	v4.13.5

Supporting documents			:	N\A
Azure DevOps location			:	N\A

Unit test evidence location 	:	N\A


Modification History:
----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				App Version				Modified By				Change Code				Reason for modification				Summary
----------------------------------------------------------------------------------------------------------------------------------------------------------


==========================================================================================================================================================
*/

/*												=============================================
																CUSTOM SCRIPT
												=============================================
														

							----------------------------------------------------------------------------------------
							
						    ----------------------------------------------------------------------------------------											*/

/*	=============================================================================================================================================================
	STANDARD:												STANDARD VARIABLE & TABLE DECLARATIONS - START
	=============================================================================================================================================================	*/
declare	 @UserId_Event						uniqueidentifier
		,@SessionUserId						uniqueidentifier
		,@SessionId							uniqueidentifier
		,@proxyuserid						uniqueidentifier
		,@LanguageId						uniqueidentifier	
		,@Debug								bit
		,@insert							uniqueidentifier		
		,@insert_str						nvarchar(max)		='insert'
		,@dt								datetime2			=getdate()
	
;

drop table if exists #t_userdisplay	

 											
create table #t_userdisplay 
(
	  UserId								uniqueidentifier
	 ,LanguageId							uniqueidentifier							
	 ,Display								nvarchar(max)
);



/*	=============================================================================================================================================================
															Standard Variable & Table Declarations - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	MODIFY:																EVENT CONFIG - START
	=============================================================================================================================================================	*/
select	 @Debug								=	1	--	0 = Execute Code						| 1 = Debug Code (will not execute core proc)

;


/*	=============================================================================================================================================================
	MODIFY:																Event Config - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	STANDARD:													GET USER AND LANGUAGE INFO - START
	=============================================================================================================================================================	*/
	--	We do not yet have a standard user to trigger scheduled events
	set		@UserId_Event		=	'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'	--	Alice		MODIFY: Depending on client
	
	select	 top 1
			 @SessionID			=	s.id
			,@SessionUserID		=	l.userid
	from	iso_core.t_login	l
	inner join
			iso_core.t_session	s
	on		s.loginid			=	l.id
	where	l.userid			=	@UserId_Event
	and		l.[url]				is not null
	order by
		l.dt desc
	
	-- Get default languageid of the user 
	select	@LanguageId			=	l.languageid
	from	iso_core.fn_inline_language(@SessionUserId)	l

	--Get Insert Operation
	select  @insert                                 = o.id
    from    iso_static.t_operation o
    where   o.[name]                                = @insert_str;

/*	=============================================================================================================================================================
	MODIFY:													CUSTOM VARIABLE & TABLE DECLARATIONS - START
	=============================================================================================================================================================	*/

declare	 --	Add / Remove variables or sections as needed
	
		@xml										xml
		,@languageid_new							uniqueidentifier			='DB55170E-FEDA-4701-A1A1-0886792B7684'		--MODIFY
;	

/*	=============================================================================================================================================================
															Custom Variable & Table Declarations - END
	=============================================================================================================================================================	*/
		

/*	=============================================================================================================================================================
	MODIFY:													ADD YOUR EVENT CODE HERE - START						
	=============================================================================================================================================================	*/
				insert into #t_userdisplay
					( UserId	
					 ,LanguageId
					 ,Display	
					)
					select  userid
							,@languageid_new
							,ud.name
					from    iso_core.t_user_display		ud
					inner join
							iso_core.t_user				u
					on		ud.userid					=u.id

					where	languageid					=@languageid
					and		ud.userid					not in (
																select userid 
																from	iso_core.t_user_display	
																where	languageid	=@languageid_new
																)


if(@Debug > 0)
begin

select 'User Display'
select * from #t_userdisplay

return
end
else 
begin

	--User Display Insert
    insert into iso_core.t_user_display 
				(
                         languageid
                        ,userid
                        ,[name]
                )     
				select	LanguageId
						,UserId
						,Display
				from	#t_userdisplay

	--Audit Record
	 insert into iso_core.t_user_display_audit (
                 dt
                ,operationid
                ,sessionid
                ,audituserid
                ,proxyuserid
                ,id
                ,languageid
                ,userid
                ,[name]
        )
        select   @dt
                ,@insert
                ,@sessionid
                ,@sessionuserid
                ,@proxyuserid
                ,tu.id
                ,tu.languageid
                ,tu.userid
                ,tu.[name]
        from    iso_core.t_user_display		tu
        inner join
                #t_userdisplay				i
        on      tu.userid                   = i.UserId
		and		tu.languageid				=@languageid_new


end



/*	=============================================================================================================================================================
	MODIFY:													Add your event code here - END
	=============================================================================================================================================================	*/


