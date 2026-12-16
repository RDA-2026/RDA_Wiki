declare @username nvarchar(max) = (select top 1 username from #temp1)
    , @email nvarchar(max) =(select top 1 email from #temp1)
 
declare @xml2 xml
= concat('<iso sessionuserid="" sessionid="" proxyuserid="" loginurl="https://site.isometrix.net">
  <credentials username="',@username,'" email="',@email,'" />
</iso>')
 
return
 
exec iso_core.spe_user_password_reset @xml = @xml2


USE [IsoMetrix_Net]
GO

/****** Object:  StoredProcedure [iso_core].[spe_user_password_reset]    Script Date: 6/13/2023 4:02:11 AM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO



CREATE procedure [iso_core].[spe_user_password_reset]
        @xml            xml
/* ~~~ with_encryption ~~~ */
/* ~~~ with_schemabinding ~~~ */
as
begin

/*
<meta>
        <company>IsoMetrix</company>
        <url>http://www.isometrix.com/</url>
        <copyright>
                ISOMETRIX CONFIDENTIAL
                (c) 2015 IsoMetrix. All Rights Reserved.
                NOTICE:  All information contained herein is, and remains the property
                of IsoMetrix and its suppliers, if any.  The intellectual and technical
                concepts contained herein are proprietary to IsoMetrix and its suppliers
                and are protected by trade secret or copyright law. Dissemination of
                this information or reproduction of this material is strictly forbidden
                unless prior written permission is obtained from IsoMetrix.
        </copyright>

        <uuid>BE4DF940-62A2-4950-98DB-979658CFCA7F</uuid>
        <type>stored procedure</type>
        <schema>iso_core</schema>
        <name>spe_user_password_reset</name>
        <author>melanie celliers</author>
        <date>20141105</date>
        <sp>v4.0.0</sp>

        <input>
        --<![CDATA[
                Example of xml file input:
                --*************************************************************************************************************** 
                declare  @xml1                  xml;
                select @xml1 = 
                        N'<iso sessionuserid="E3A6E781-DE42-4D8C-BCDB-9ADF4818BEDA" sessionid="091E3D1D-1942-44EA-8767-E9AC4EA20749" proxyuserid="81E472E2-F5B4-402A-9C56-14B0C7AB646E" loginurl="http://zaiso-qa01/IsoMetrix.QMS.V3.8.2.edition2/login.asp" returnresult="1">
                                <credentials username="å®‰è¿ª" email="qanotifications@isometrix.com"/>
                                <credentials username="alice" email="qanotifications@isometrix.com"/>
                        </iso>';                
                begin tran                 
                        exec iso_core.spe_user_password_reset @xml1                
                rollback tran
                --*************************************************************************************************************** 
                @sessionid      -- uniqueidentifier of the session 
                @sessionuserid  -- uniqueidentifier of the user making the change
                @proxyuserid    -- uniqueidentifier - if the user is a super user and wants to mimic the permissions of another user
                @loginurl       -- this is the url that will be sent to the user in the email
                @username       -- the username entered in the 'forgot password' screen
                @email          -- the email address entered on the forgot password screen, to which the email link is sent 
        ]]>
        </input>        

        <output>
        --<![CDATA[
                Result set 0  -->  
                        dt                   date and time that the mail was sent
                        recipients           semi-colon-delimited list of recipients
                        [subject]            email subject
                        body_format          format: html or text
                        body                 email body
                        profile_name         the name of the database mail profile which will be used when sending
                        [status]             0 queued successfully. anything greater than 0 is an error 
                        errormessage         the message returned by sp_send_dbmail

                Result set 1 -->
                        sessionuserid
                        sessionid
                        proxyuserid
                        id
                        userid
                        resetkey
                        rv
                        operation_name
                
                Result set 2  -->
                        resultset
                        name

                Result set 3  --> the status 
                        status          - 0 = success, 1 = failure
                        debugid         - iso_core.t_debug.id
                        ms              - execution time in milliseconds
        ]]>
        </output>
        
        <purpose>
        --<![CDATA[
                This script runs when the user clicks forgot password (or when the datacapturer wishes to change the users passwords). 
                It verifies that the username and email are correct and are linked to each other.  
                Then it stores a record for that user with a unique key and sends a reset password link to the email address. 
        ]]>
        </purpose> 
</meta>
*/
set nocount on
set xact_abort on
begin try
        /* START */
        /* ~~~ boilerplate_begin_try ~~~ */
        declare  @trancount                     int
                ,@success                       tinyint
                ,@yes                           tinyint
                ,@no                            tinyint
                ,@starttime                     datetime2(3)
                ,@total_worker_time             int
                ,@debugid                       uniqueidentifier
                ,@debugenter                    bit
                ,@schemaname                    sysname
                ,@proceduername                 sysname
                ,@susername                     sysname
                ,@hostname                      nvarchar(128)
        ;

        select   @trancount                     = @@TRANCOUNT
                ,@success                       = 0
                ,@yes                           = 1
                ,@no                            = 0
                ,@starttime                     = current_timestamp
                ,@schemaname                    = object_schema_name( @@procid )
                ,@proceduername                 = object_name( @@procid )
                ,@susername                     = isnull( nullif( current_user, 'dbo' ), system_user )
                ,@hostname                      = host_name()
        ;

        -- use settings functions to retrieve these values
        -- from settings table
        set     @debugenter                     = ( select [value] from iso_core.fn_inline_setting_by_term( N'sql_system_debug_on_enter', null ));

        /* ~~~ boilerplate_begin_try ~~~ */
        /* END */

        -- before we insert into an audit table fetch neccessary audit variables that will be reused throughout the stored procedure
        declare  @insert                                uniqueidentifier
                ,@update                                uniqueidentifier
                ,@dt                                    datetime2(3)
                ,@status                                bit
                ,@rv_xml                                int
                ,@rv_tbl                                int
                ,@rv_msg                                nvarchar(max)
                ,@true                                  bit
                ,@false                                 bit
                ,@resetpassword_term_name               nvarchar(max)
                ,@sessionuserid                         uniqueidentifier
                ,@sessionid                             uniqueidentifier
                ,@proxyuserid                           uniqueidentifier
                ,@returnresult                          bit
                ,@loginurl                              nvarchar(max)
                ,@resetquerystring                      nvarchar(max)
                ,@recipients                            varchar(max)
                ,@subject                               nvarchar(255)
                ,@body                                  nvarchar(max)
                ,@termname                              nvarchar(400)
                ,@userid                                uniqueidentifier
                ,@suserid                               uniqueidentifier
                ,@rv_code                               int
                ,@rv_severity                           int
                ,@collation                             nvarchar(max)
                ,@sql                                   nvarchar(max)
                ,@params                                nvarchar(max)
        ;


        -- table variable to store shredded contents of the incoming xml
        create table #param
        (
                 id                                     int                     identity(1, 1)  primary key
                ,val                                    xml
        );
        create primary xml index pixx_param_val on #param( val );
        
        create table #id (
                 operation                              uniqueidentifier
                ,id                                     uniqueidentifier
                ,operation_name                         nvarchar(max)
        );

        -- table variable to store shredded contents of the incoming xml
        create table #t_user_password_reset 
        (
                  username                              nvarchar(max)
                 ,emailaddress                          nvarchar(max)
                 ,userid                                uniqueidentifier
                 ,valid                                 tinyint
                 ,resetkey                              uniqueidentifier
                 ,resetdate                             datetime2(3)
                 ,message_subject                       nvarchar(255)
                 ,message_body                          nvarchar(max)
                 ,message_sent                          bit
                 ,user_display                          nvarchar(max)
                 ,termname                              nvarchar(400)
        );

        -- set the date to the current date
        select   @dt                                    = current_timestamp
                ,@resetpassword_term_name               = N'email_message_reset_password'        --or welcome message for first time logins
                ,@status                                = 0
                ,@rv_xml                                = 0
                ,@rv_tbl                                = 0
                ,@true                                  = 1
                ,@false                                 = 0
                ,@resetquerystring                      = N'/login.aspx?reset='
                ;

        select  @rv_code                                = s.value 
        from    iso_core.fn_inline_setting_by_term( N'sql_system_debug_default_error_number', null) s;

        select  @rv_severity                            = s.value 
        from    iso_core.fn_inline_setting_by_term( N'sql_system_debug_default_error_severity', null) s;
 
        select  @insert                                 = o.id
        from    iso_static.t_operation o
        where   o.name                                  = N'insert';

        select  @update                                 = o.id
        from    iso_static.t_operation o
        where   o.name                                  = N'update';

        -- get the sessionuserid, proxyuserid and sessionid of the front-end user who is making this change
        select   @sessionuserid                         = ( select f.value from iso_core.fn_inline_xpath_uuid(x.d.value( N'@sessionuserid', N'nvarchar(max)')) f )
                ,@sessionid                             = ( select f.value from iso_core.fn_inline_xpath_uuid(x.d.value( N'@sessionid', N'nvarchar(max)')) f )
                ,@proxyuserid                           = ( select f.value from iso_core.fn_inline_xpath_uuid(x.d.value( N'@proxyuserid', N'nvarchar(max)')) f )
                ,@loginurl                              = ( select f.value from iso_core.fn_inline_xpath_nvarchar(x.d.value( N'@loginurl', N'nvarchar(max)')) f )
                ,@returnresult                          = ( select f.value from iso_core.fn_inline_xpath_bit(x.d.value( N'@returnresult', N'nvarchar(max)')) f )
        from    @xml.nodes( N'//iso' ) x(d);


        --get collation
        select  @collation                              = l.collation
        from    iso_core.t_language l
        where   l.id                                    = (select languageid from iso_core.fn_inline_language(@sessionuserid));

        -- shred the incoming xml and capture the values into a table variable
        -- shred once because performance expensive & reuse table variable inexpensive.
        insert into #param( val )
        select  @xml;

		

        insert  into #t_user_password_reset
        (
                 username
                ,emailaddress
        )
        select   ( select f.value from iso_core.fn_inline_xpath_nvarchar(x.value( N'@username', N'nvarchar(max)')) f )
                ,( select f.value from iso_core.fn_inline_xpath_nvarchar(x.value( N'@email', N'nvarchar(max)' )) f )
        from    #param
        cross apply
                val.nodes( N'//iso/credentials' ) p(x);

			

        -- add a reset key now, so that we can make use of it in the next statement
        update  #t_user_password_reset
        set     resetkey                                = newid()
        where   resetkey                                is null
        and     username                                is not null
        and     emailaddress                            is not null
        ;

        select  @params = N'
                 @dt                                    datetime2(3)
                ,@true                                  bit
                ,@false                                 bit
        ';
        -- check username and email are correct and save to temp table
        select  @sql                                    = concat(coalesce(@sql,N''),N'
        update   r
        set      r.userid                               = u.id
                ,r.resetdate                            = @dt
                ,r.valid                                = case when ((u.username collate ',@collation ,N'  = r.username collate ',@collation ,N') 
                                                                     and (u.email collate ',@collation ,N' = r.emailaddress collate ',@collation ,N'))
                                                               then @true
                                                               else @false
                                                          end
                
                ,r.user_display                         = (     select a.name
                                                                from   iso_core.t_user_display a 
                                                                where  a.userid                 =  u.id 
                                                                and    a.languageid             = (select languageid from iso_core.fn_inline_language(u.id))
                                                          )         
        from    iso_core.t_user u        
        inner join      
                #t_user_password_reset r
        on      u.email collate ',@collation ,N'        = r.emailaddress collate ',@collation ,N' 
        where   u.username collate ',@collation ,N'     = r.username collate ',@collation ,N'
        
        and     r.username                                                is not null
        and     r.emailaddress                                            is not null
        ;');

        exec sp_executesql       @sql                   = @sql
                                ,@params                = @params
                                ,@dt                    = @dt
                                ,@true                  = @true
                                ,@false                 = @false
        ;

        if exists (select top 1 null FROM #t_user_password_reset where userid is null)
                throw 51000, 'A username and email combination does n''t exist', 1;

        --Check if the user is allowed to change their password
        update  r
        set     r.message_body                          = case isnull(a.password_cannot_change, @false) 
                                                                when @false then
                                                                        ( select  v.value 
                                                                          from    iso_core.fn_inline_setting_by_term( N'email_message_reset_password'
                                                                                        ,(select languageid from iso_core.fn_inline_language(r.userid))   ) v
                                                                        )
                                                                when @true then
                                                                        ( select  v.value 
                                                                          from    iso_core.fn_inline_setting_by_term( N'email_message_cannot_reset_password'
                                                                                        ,(select languageid from iso_core.fn_inline_language(r.userid))   ) v
                                                                        )
                                                          end
               ,r.termname                                = case isnull(a.password_cannot_change, @false)
                                                                when @false then N'email_message_reset_password'
                                                                when @true then N'email_message_cannot_reset_password'
                                                            end
               ,r.message_subject                        = case isnull(a.password_cannot_change, @false)
                                                                when @false then (      select  tr.[name]
                                                                                        from    iso_core.t_term t
                                                                                        inner join
                                                                                                iso_core.t_translation tr
                                                                                        on      t.id = tr.termid
                                                                                        where   t.[name]        = N'email_message_reset_password'
                                                                                        and     tr.languageid   = coalesce((select languageid from iso_core.fn_inline_language(r.userid) )
                                                                                                                        , (select [value] from iso_core.fn_inline_setting_by_term(N'default_language', null)) ) )
                                                                when @true then (       select  tr.[name]
                                                                                        from    iso_core.t_term t
                                                                                        inner join
                                                                                                iso_core.t_translation tr
                                                                                        on      t.id            = tr.termid
                                                                                        where   t.[name]        = N'email_message_cannot_reset_password'
                                                                                        and     tr.languageid   = coalesce((select languageid from iso_core.fn_inline_language(r.userid) )
                                                                                                                        , (select [value] from iso_core.fn_inline_setting_by_term(N'default_language', null)) ) )
                                                            end
        from    #t_user_password_reset r
        inner join
                iso_core.t_user_account a
        on      r.userid                                = a.userid
        ;

		

        update  r
        set     r.message_body                          =       replace(
                                                                replace(
                                                                replace(
                                                                replace(r.message_body 
                                                                ,N'{{userdisplay}}',r.user_display)
                                                                ,N'{{username}}',r.username)
                                                                ,N'{{reseturl}}',concat( @loginurl,@resetquerystring, replace( r.resetkey, N'-', N'' )))
                                                                ,N'{{url}}', @loginurl)
        from    #t_user_password_reset r
        inner join
                iso_core.t_user_definition d
        on      r.userid                                = d.userid
        and     r.username                              is not null
        and     r.emailaddress                          is not null
        ;

 
        if @trancount = 0
                begin tran;

        -- handle updates --  target existing records where id has a value
        update   r
        set      r.userid                               = tl.userid
                ,r.resetdate                            = tl.resetdate
                ,r.resetkey                             = tl.resetkey
        output  @update, deleted.id, N'update'
        into    #id
        from    #t_user_password_reset tl
        inner join
                iso_core.t_user_password_reset r
        on      tl.userid                               = r.userid
        where   tl.userid                               is not null
        and     tl.valid                                = @true
        ; 

        -- handle inserts  -- target new records where id="" or id is null
        insert into iso_core.t_user_password_reset 
        (
                 userid
                ,resetdate
                ,resetkey
        )
        output  @insert, inserted.id, N'insert'
        into    #id
        select   t.userid
                ,@dt
                ,t.resetkey
        from    #t_user_password_reset  t
        left join
                iso_core.t_user_password_reset r
        on      t.userid                                = r.userid
        where   r.userid                                is null
        and     t.valid                                 = @true;


        --set the password to enforce change
        update  a
        set     a.password_change_enforce                       = @true
        from    iso_core.t_user_account a
        inner join
                #t_user_password_reset r
        on      r.userid                                        = a.userid
        where   isnull(r.valid, @false)                         = @true;
       
         -- auditing next
        insert into iso_core.t_user_password_reset_audit 
        (
                 dt
                ,operationid
                ,sessionid
                ,audituserid
                ,proxyuserid
                ,userid
                ,emailaddress
                ,username
                ,resetdate
                ,resetkey
        )
        select   @dt
                ,case when i.operation                  = @insert
                        then    @insert
                        else    @update
                 end
                ,@sessionid
                ,isnull(@sessionuserid, r.userid)
                ,@proxyuserid  
                ,r.userid
                ,t.emailaddress
                ,t.username
                ,r.resetdate
                ,r.resetkey
        from    iso_core.t_user_password_reset r
        inner join
                #t_user_password_reset t
        on      r.userid                                = t.userid
        inner join
                #id i
        on      r.id                                    = i.id;
        
        -- add failures to audit table
        insert into iso_core.t_user_password_reset_audit 
        (
                 dt
                ,operationid
                ,sessionid
                ,audituserid
                ,proxyuserid
                ,userid
                ,emailaddress
                ,username
                ,resetdate
                ,resetkey
        )
        select   @dt
                ,null
                ,@sessionid
                ,isnull(@sessionuserid, r.userid)
                ,@proxyuserid
                ,r.userid
                ,r.emailaddress
                ,r.username
                ,isnull(r.resetdate, @dt)
                ,r.resetkey
        from    #t_user_password_reset r
        where   isnull(r.valid, @false)                         = @false
        and     r.username                                      is not null
        and     r.emailaddress                                  is not null;

        /****************************************************************************************************************************/
        -- return result sets
        -- result set 0
		--select * from #t_user_password_reset
		--select top 1 r.userid from #t_user_password_reset r where r.message_sent is null and r.valid = @true
        while (select top 1 r.userid from #t_user_password_reset r where r.message_sent is null and r.valid = @true) is not null
        begin
		--select 'Oyunaa'
                select   top 1 @recipients                              = r.emailaddress
                        ,@body                                          = r.message_body
                        ,@userid                                        = r.userid
                        ,@termname                                      = r.termname
                        ,@subject                                       = r.message_subject
                from    #t_user_password_reset r
                where   r.message_sent                                  is null
                and     r.valid                                         = @true
                ;

                if @sessionuserid is null
                begin
                        select  @suserid                                = isnull(@sessionuserid,@userid);
                end;

                declare @suppress_result                                bit
                select  @suppress_result                                = case when @@nestlevel = 1 then 0 else 1 end


        /****************************************************************************************************************************/
                exec iso_core.spe_sendmail
                         @sessionid                                     = @sessionid
                        ,@sessionuserid                                 = @suserid
                        ,@proxyuserid                                   = @proxyuserid
                        ,@recipients                                    = @recipients
                        ,@subject                                       = @subject
                        ,@body                                          = @body
                        ,@termname                                      = @termname
                        ,@suppress_result                               = @suppress_result
                        ;

                update  #t_user_password_reset
                set     message_sent                                    = 1
                where   message_sent                                    is null
                and     userid                                          = @userid
                and     valid                                           = @true;
        end;

        if @trancount = 0
                commit tran;

        /****************************************************************************************************************************/
        if (@@nestlevel = 1) or (isnull(@returnresult,0) = 1)
        begin
                -- result set 1
                -- resultset with all the fields inserted and updated from the incoming xml
                select   isnull(@sessionuserid, r.userid)                               as sessionuserid
                        ,@sessionid                                                     as sessionid
                        ,@proxyuserid                                                   as proxyuserid
                        ,r.id                                                           as id
                        ,r.userid                                                       as userid
                        ,r.resetkey                                                     as resetkey
                        ,convert( nvarchar(max), convert(varbinary(max), r.rv), 1 )     as rv
                        ,convert( nvarchar(max), convert(varbinary(max), u.rv), 1 )     as userrv
                        ,convert( nvarchar(max), convert(varbinary(max), a.rv), 1 )     as accountrv
                        ,i.operation_name                                               as operation_name
                from    iso_core.t_user_password_reset r
                inner join
                        iso_core.t_user u
                on      u.id                                                            = r.userid
                inner join
                        iso_core.t_user_account a
                on      a.userid                                                        = r.userid
                inner join 
                        #id i
                on      r.id                                                            = i.id;

                /****************************************************************************************************************************/
                -- result set 2

                select 0 as resultset, N'emails' as name; 
        end;

        /****************************************************************************************************************************/
        /* START */
        /* ~~~ boilerplate_end_try ~~~ */
        set  @total_worker_time = cast( datediff( ms, @starttime, current_timestamp ) as int );

        if @debugenter = 1
        begin
                exec iso_core.spe_debug
                        @sql_parameter                  = @xml
                      , @sql_schema                     = @schemaname
                      , @sql_procedure                  = @proceduername

                      , @sql_suser_name                 = @susername
                      , @sql_host_name                  = @hostname
                      , @sql_total_worker_time          = @total_worker_time
                      , @sql_nestlevel                  = @@nestlevel;
        end;

        if @trancount = 0
                select   @success                       as [status]
                        ,@debugid                       as debugid
                        ,@total_worker_time             as ms;

        /* ~~~ boilerplate_end_try ~~~ */
        /* END */

end try
begin catch
        /* START */
        /* ~~~ boilerplate_catch ~~~ */
        if xact_state() = -1
        begin
            rollback;

            declare @sql_message                   nvarchar(2048)       = error_message()
                  , @sql_error_number              int                  = error_number()
                  , @sql_error_state               int                  = error_state()
                  , @sql_error_severity            int                  = error_severity()
                  , @sql_error_line                int                  = error_line()

            exec iso_core.spe_debug
                  @sql_parameter                = @xml
                , @sql_schema                   = @schemaname
                , @sql_procedure                = @proceduername

                , @sql_error_message            = @sql_message
                , @sql_error_number             = @sql_error_number
                , @sql_error_state              = @sql_error_state
                , @sql_error_severity           = @sql_error_severity
                , @sql_error_line               = @sql_error_line

                , @sql_suser_name               = @susername
                , @sql_host_name                = @hostname
                , @sql_total_worker_time        = @total_worker_time
                , @sql_nestlevel                = @@nestlevel;
        end;
        else if xact_state() = 0 and @debugenter = 1
        begin
            set  @total_worker_time = cast( datediff( ms, @starttime, current_timestamp ) as int )

            exec iso_core.spe_debug
                  @sql_parameter                    = @xml
                , @sql_schema                       = @schemaname
                , @sql_procedure                    = @proceduername
                , @sql_suser_name                   = @susername
                , @sql_host_name                    = @hostname
                , @sql_total_worker_time            = @total_worker_time
                , @sql_nestlevel                    = @@nestlevel;
        end;

        if @trancount = 0
                select   @sql_error_number              as [status]
                        ,@debugid                       as debugid
                        ,@total_worker_time             as ms;

        throw;
        /* ~~~ boilerplate_catch ~~~ */
        /* END */
end catch
end;
GO

--USE [IsoMetrix_Client_Masthead_Prod]
--GO
/****** Object:  StoredProcedure [iso_bespoke].[sp_dataloadintoisometrix_usersecurity]    Script Date: 2024/04/12 9:55:55 AM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
Created By				: Munkh-Erdene Tsolmonbayar

Date					: 2023/08/16
Funtion					: Import/Integration for Stakeholder and Users	-	Developed for Lancet laboratories
Supporting Documents	: 
 
Deployment Site			: https://isometrix.lancetlaboratories.co.za

EventName				: DailyJob_DataLoadIntoIsometrix_Employees
Execution				: Daily at 1AM
Replicator Module		: Stakeholder Individuals and Users

pardzai.mugwidi
pardzai.mugwidi@lancet.co.za
PARADZAI MUGWIDI

Modification History:
----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				Modified By				Change Code			Reason for modification
----------------------------------------------------------------------------------------------------------------------------------------------------------

----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
*/
-- previous step on the job (update employees) 
-- # indicates current job
-- 1. exec [iso_bespoke].[sp_insertupdate_integration_masthead_userlist] 
-- #. exec [iso_bespoke].[sp_dataloadintoisometrix_usersecurity] 

--create or alter procedure [iso_bespoke].[sp_dataloadintoisometrix_usersecurity]
--as
--begin

declare	@debug bit = 1; -- 0: run script, 1: debug script

begin try -- main try start 
    -------------------------------------------------------------------------------------------------------------------------
    --DROP ALL TEMP TABLES IF THEY EXIST
    -------------------------------------------------------------------------------------------------------------------------
    drop table if exists #temp;
	
	-------------------------------------------------------------------------------------------------------------------------
    --CREATE ALL TEMP TABLES
    -------------------------------------------------------------------------------------------------------------------------	

	create table #temp (
		id bigint identity(1,1)
		,recordid uniqueidentifier
        ,userid nvarchar(255) collate Latin1_General_CI_AS
        ,email nvarchar(255) collate Latin1_General_CI_AS
		,username nvarchar(255) collate Latin1_General_CI_AS
		,isProcessed int 
    );

    -------------------------------------------------------------------------------------------------------------------------
    --CREATE ALL TEMP TABLES
    -------------------------------------------------------------------------------------------------------------------------

    /***********************************************************************************************************************/
    ------------------------------------DECLARATION OF VARIABLES--------------------------------------------------							
    /***********************************************************************************************************************/
    Declare  
        @sessionuserid Uniqueidentifier
        ,@sessionid Uniqueidentifier
        ,@languageid UniqueIdentifier
        ,@xml Xml
        ,@bit_bi_debug Bit = @debug
        ,@txt_eventName nvarchar(max)
        ,@addInfoText nvarchar(max)
        ,@TvpOrImport bit = 1
        ,@SkipMaterialization bit = 0 
        ,@SkipEvents bit = 0

     /*--------------------------------------------- acronyms ---------------------------------------------*/
      --si	--Stakeholder Individual
      --xxx	XXXXXXX

      /*------------------------------------------- module info --------------------------------------------*/
  
      /*------------------------------------------- module info --------------------------------------------*/		
        
      /*-------------------------------------- module definition info --------------------------------------*/
        
      /*------------------------------------------- Start Stakeholder Individual --------------------------------------------*/		
      /*------------------------------------------- End Stakeholder Individual --------------------------------------------*/

      /*-------------------------------------- module definition info --------------------------------------*/
      ,@sourceid_levellist UniqueIdentifier = N'CCBF511A-4701-4AE2-8C41-17AC3CC1900E'	--LevelList
      ,@sourceid_viewlist UniqueIdentifier = N'F2944F64-A231-4273-9388-CB22351B6396'	--ViewList
      ,@sourceid_userlist uniqueidentifier = N'7bff7361-a659-4c00-999f-63b5add09f01' --Userlist
      ,@sourceid_title uniqueidentifier = N'E55D22FE-83D8-4D3F-AE31-439926D38694' --Titlelist
	  ,@sourceid_region uniqueidentifier = N'9A82458F-14EB-4D91-9961-C08DA8748226'
      ,@sourceid_nationality uniqueidentifier = N'A5C5C027-DEC9-4B56-90E4-F345B673A02A' --Nationality
      ,@state_visible_id_active Uniqueidentifier = N'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
      ,@state_visible_id_inactive Uniqueidentifier = N'69F5C323-0A31-4EAE-AEB2-2E6B4F935CDD'
      ,@ELAB Uniqueidentifier	= N'DD94C8D1-CB5A-4148-A1B7-CE88EE5579F7'
          
      /*---------------------------------------------------------------------------------------------------------------------------*/
      ,@accountLock_adminLocked Uniqueidentifier = '3028C472-EF64-46DC-AECF-D34B0F99A31B' --admin lock
      ,@user_template_LineManager Uniqueidentifier = '38288667-36E3-40E4-AED0-B9B6F54A7C72' --Line manager
      ,@user_template_JobProfile Uniqueidentifier = '80805C06-49DE-4509-9A15-1FE0B1B86F79' --Job profile
      ,@user_template_Title Uniqueidentifier = 'A517E7C1-EB8E-42A4-BFA3-CFA8C623FA4A' --Title
      ,@user_template_alternativemail Uniqueidentifier = '1FEBF06B-04B3-4FA8-99DD-C0D2E2B791F0' --laetrnative email
      ,@user_template_homenumber Uniqueidentifier	= '1A1DF463-589A-4304-8B49-D529B7C6647B' --home number
      ,@user_template_workaddress Uniqueidentifier = '084545B5-7E07-4594-9596-B3E369048A5D' --workaddress
      ,@user_template_homeaddress Uniqueidentifier = '866FE52C-FFDD-4BFA-8E78-0673EBEB3FF6' --homeaddress
      ,@user_template_designation Uniqueidentifier = '32EC01E1-2FE2-4494-BC7B-1B5797AC3CF6' --designation
      ,@user_template_department Uniqueidentifier	= 'b63012ab-c12f-48f4-a7b7-b0a0083bd62d' --udf_department
    
      ,@user_template_mobilenumber Uniqueidentifier =	'295fd3be-3838-4d9e-88d2-ef2ad9fea576' --mobile number
      ,@user_template_surName Uniqueidentifier = 'a834e5ed-a31d-4d48-888c-dbb75830cde6' --Surname
      ,@user_template_firstName Uniqueidentifier = '38ab8b84-24ff-47f4-bb63-f7c20f413ad6' --First name
      ,@user_template_email uniqueidentifier = '8b10ce85-1056-48e7-952d-6f51d1a446e2' -- email
      ,@user_template_userid uniqueidentifier = 'cd541782-991f-4646-affa-7536b4eb8bda' -- udf user id 
      ,@user_default_interface Uniqueidentifier = '8bebf651-875b-4fe2-b666-137ccf5ffd3f' -- EHS Solution Interface 

	    ,@user_group_logger uniqueidentifier = '67ba5395-0764-43bd-988a-7729a25ae300' -- Logger
      ,@user_group_clientslaacorprate Uniqueidentifier = '09b3a62d-2aab-4dc6-8cbb-fb6a46a3d41e' --IsoMetrixFullUserIA
	    ,@viewid_general uniqueidentifier = '2D05206F-B706-475B-B686-840A9B892278'
      
      ,@level_headoffice uniqueidentifier = 'c809d2ab-b70a-4661-a60c-c0c8ff4882f0'
      ,@levelview_main uniqueidentifier = '12832995-FD5D-47D1-969B-874EB9C1D508'

      /*-------------------------------------- declaration of any user defined source items ---------------------------------------*/

      /*----------------------------------------- adhoc variables  -----------------------------------------*/
            
      /*------------------------------------------ acronyms --------------------------------------------*/
      --	@id_			UniqueIdentifier	--dropdown/checkbox list
      --	@txt_			NVarChar(Max)		--nvarchar(text) / conversion of source items into text
      --	@dec_			Decimal(19,5)		--nvarchar(decimal) 
      --	@bit_			Bit					--checkbox / any boolean values
      --	@int_			Int					--for any integer variables that would be required
      --	@dt_			Date				--Dates
      /*------------------------------------------ acronyms --------------------------------------------*/
          
      ,@int_batchid int
      ,@id int	 --only for while counter
      ,@counter int 
      ,@count1 int 
      ,@count2 int 
      ,@newUserId nvarchar(max) = ''
      ,@counter1 INT
      ,@viewnumber INT
      ,@currentLevelview uniqueidentifier
      ,@currentUserGroupID uniqueidentifier = '09b3a62d-2aab-4dc6-8cbb-fb6a46a3d41e'
      ,@useremail nvarchar(max)
      ,@username nvarchar(max)
      /*----------------------------------------- adhoc variables  -----------------------------------------*/

      /***********************************************************************************************************************/
      ------------------------------------DECLARATION OF VARIABLES---------------------------------------------------							
      /***********************************************************************************************************************/
      ,@curNewUserRow int
      ,@maxNewUserRow int
      ,@curNewUserPermissionRow int
      ,@maxNewUserPermissionRow int
      ,@currentNewUserId uniqueidentifier
      ,@currentNewLevelviewId uniqueidentifier
	  ,@currentLevelId uniqueidentifier 
	  ,@currentLevelViewId uniqueidentifier
	  ,@currentViewId uniqueidentifier 
      ,@currentNewUserGroupID uniqueidentifier
      ,@currentOrgStructureId uniqueidentifier
      /***********************************************************************************************************************/
      ----------------------------------- Own Select Statements / Logic--------------------------------------------------------
      /***********************************************************************************************************************/
      -------Get Session and user id

      select Top 1 
        @sessionid =	s.id
        ,@sessionuserid =	l.userid
      from iso_core.t_user u
      Join iso_core.t_login l on l.userid = u.id
      Join iso_core.t_session s On s.loginid	=	l.id
      Where u.id = 'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'
      order by l.sq desc 
    
      -- This will set the languageid to the default language for the user, otherwise English
      Select   
        @languageid		=	IsNull
      ((Select  l.languageid From iso_core.fn_inline_language(@sessionuserid) l)
      ,(Select top 1 id from iso_core.t_language where [name] = 'English'));
	
	/***********************************************************************************************************************/
    -------------------------------------------Import for Users--------------------------------------------------------------
    /***********************************************************************************************************************/

	insert into #temp (recordid, userid, email, username, isProcessed)
	select u.id, ud.value_nvarchar, u.email, u.username, 0
	from iso_core.t_user u
	left join iso_core.t_user_definition ud 
	on ud.userid = u.id
	and ud.usertemplateid = @user_template_userid
	left join iso_core.t_user_account ua
	on ua.userid = u.id 
	where u.state_visible_id = @state_visible_id_active
	and ud.value_nvarchar is not null
	and ua.password_change_enforce is not null
	--and u.username = 'logger';

	select count from #temp
	return 

	while exists (select top 1 id from #temp where isProcessed = 0) 
	begin 
		set @id = (select top 1 id from #temp where isProcessed = 0);
		set @username = (select top 1 username from #temp where isProcessed = 0);
		set @useremail = (select top 1 email from #temp where isProcessed = 0);
		
		select 
			@xml = (
				SELECT  
					try_convert(nvarchar(max),@sessionuserid) AS N'@sessionuserid'
					,try_convert(nvarchar(max),@sessionid) AS N'@sessionid'
					,N'' AS N'@proxyuserid'
					,'https://riskmaster2.masthead.co.za' AS N'@loginurl'
					,(  
						select 
							@username AS N'@username'
							,@useremail AS N'@email'
						for Xml Path(N'credentials'), Type 
					) For Xml Path(N'iso'), Type 
            )

		if(@debug = 1) 
        begin -- debug start
			select @xml
        end  -- debug end 
        else if @debug = 0
        begin -- execute xml start 
			begin try -- try start
				exec [iso_core].[spe_user_password_reset]
					@xml  = @xml;
			end try -- try end
			begin catch -- catch start
				select 
					ERROR_MESSAGE() AS ErrorMessage
					,ERROR_NUMBER() AS ErrorNumber
					,ERROR_SEVERITY() AS ErrorSeverity
					,ERROR_STATE() AS ErrorState
					,ERROR_LINE() AS ErrorLine
					,ERROR_PROCEDURE() AS ErrorProcedure
					,N'USER PASSWORD RESET ERROR'
			end catch -- catch end 
        end -- execute xml end 
		update #temp
		set isProcessed = 1
		where id = @id;
	end
    /***********************************************************************************************************************/
    --------------------------------------------------------- End -----------------------------------------------------------
    /***********************************************************************************************************************/
    end try -- main try end 
    begin catch -- main catch start    
      select 
        'main error'
        ,ERROR_MESSAGE() AS ErrorMessage
        ,ERROR_NUMBER() AS ErrorNumber
        ,ERROR_SEVERITY() AS ErrorSeverity
        ,ERROR_STATE() AS ErrorState
        ,ERROR_LINE() AS ErrorLine
        ,ERROR_PROCEDURE() AS ErrorProcedure
        ,N'MAIN ERROR'
      -- exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchID = @Integration_BatchID, @BatchStatus = 8
    end catch -- main catch end 
  --end -- main -end 
--end  -- proc end 

