
use [IsoMetrix_Client_Impala_Copy_Prod]

/*														=========================================
													 	     SQL EMAIL NOTIFICATION TEMPLATE
														=========================================

							----------------------------------------------------------------------------------------
							Look for the "MODIFY:" keyword which shows the sections in which to add your custom code
							----------------------------------------------------------------------------------------

	The following variables will be passed through by the platform, therefore they are not declared inside this script.

	These variables need to be declared temporarily during development / testing / debugging to simulate the platform's behaviour.

			 @recordid_event					uniqueidentifier	=	Id of the record which triggered the event
			,@instanceid_event					uniqueidentifier	=	Id of the instance in which the record which triggered the event resides
			,@xml								xml					=	xml containing user / language info of the user that triggered the event


	=============================================================================================================================================================	
							Comment in THIS line during development / testing / debugging	|	Comment out when deploying the script
--	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	STANDARD:										DEVELOPMENT / TESTING VARIABLE DECLARATIONS & ASSIGNMENTS - START
	=============================================================================================================================================================	*/
	
	declare  @xml							xml
			,@recordid_event				uniqueidentifier
			,@instanceid_event				uniqueIdentifier	=	'CD86F2E0-EF09-4BD3-A159-C2E47D41D514'	--	Environment incident - Action 
			,@RecordNumber_Test				int					=	4325

			,@SessionUserId_Test			uniqueIdentifier	
			,@SessionId_Test				uniqueIdentifier
			,@LanguageId_Test				uniqueIdentifier	=	'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'	--	English
			,@StateVisibleId_Active			uniqueidentifier	=	'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
	;

	-- Get @SessionUserId and @SessionId for an active super user
	select	 
		top 1
		@SessionUserId_Test		=	u.id
		,@SessionId_Test			=	s.id
	from	
		iso_core.t_user				u 
	inner join
		iso_core.t_user_account		ua
	on	
		ua.userid					=	u.id
	and	
		ua.super					=	1
	inner join
		iso_core.t_login			l
	on	
		l.userid					=	u.id
	inner join
		iso_core.t_session			s
	on	
		s.loginid					=	l.id
	where	
		u.state_visible_id			=	@StateVisibleId_Active
	order by
		s.rv desc
	;

	select	 @recordid_event		=	(	select	
												id
											from	
												iso_trans.t_module	m 
											where		
												m.instanceid		=	@instanceid_event 
											and		
												m.recordnumber		=	@RecordNumber_Test
										)
		,@xml						=	concat(N'<iso sessionuserid="', @SessionUserId_Test, '" sessionid="', @SessionId_Test, '" proxyuserid="" languageid="', @LanguageId_Test,'"></iso>')
	;

--	=============================================================================================================================================================
--	STANDARD:										Development / Testing Variable Declarations & Assignments - END
--	=============================================================================================================================================================	*/

/*	=============================================================================================================================================================
	STANDARD:												STANDARD VARIABLE & TABLE DECLARATIONS - START
	=============================================================================================================================================================	*/

		Declare  
		 @sessionuserid												Uniqueidentifier
		,@sessionid													Uniqueidentifier
		,@proxyuserid												UniqueIdentifier
		,@languageid												UniqueIdentifier		
		,@usergroup													UniqueIdentifier			
		,@fromAddress												nvarchar(max)
		,@back_tolink												nvarchar(max)		
        ,@people NVARCHAR(max) = ''
		,@userrole NVARCHAR(max) = ''
		,@recipients nvarchar(max)=''
        ,@i int = 1
				
/*	=============================================================================================================================================================
															Standard Variable & Table Declarations - END
	=============================================================================================================================================================	*/

	
/*	=============================================================================================================================================================
	STANDARD:													GET USER AND LANGUAGE INFO - START
	=============================================================================================================================================================	*/

	select	 @SessionUserId					=	(	select	f.[value]
													from	iso_core.fn_inline_xpath_uuid(x.d.[value](N'@sessionuserid',	N'nvarchar(max)')) f
												) 
			,@SessionId						=	(	select	f.[value]
													from	iso_core.fn_inline_xpath_uuid(x.d.[value](N'@sessionid',		N'nvarchar(max)')) f
												)
			,@ProxyUserId					=	(	select	f.[value]
													from	iso_core.fn_inline_xpath_uuid(x.d.[value](N'@proxyuserid',		N'nvarchar(max)')) f
												)
	from	@xml.nodes(N'//iso') x(d)

	select	@LanguageId						=	isnull	(	(	select	top 1 
																(	
																	select f.value 
																	from iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f
																)
																from	@xml.nodes(N'//iso') x(d)
														)
														,(	select	l.languageid
															from	iso_core.fn_inline_language(@SessionUserId) l 
														)
													)
/*	=============================================================================================================================================================
	STANDARD:													Get User And Language Info - END
	=============================================================================================================================================================	*/

	--select @SessionUserId as sessionuserid, @SessionId as sessionid, @ProxyUserId, @LanguageId
	--return
	
/*	=============================================================================================================================================================
	MODIFY:													CUSTOM VARIABLE & TABLE DECLARATIONS - START
	=============================================================================================================================================================	*/
	
	declare --	Add / Remove variables or sections as needed
		------------------------------------------------------------------------------------------------------------------
		--												Variables
		------------------------------------------------------------------------------------------------------------------
		@counter											int					=	1
		,@cases												int
		,@sunday											int
		,@saturday 											int
		,@publicHoliday 									int
		,@date1 											datetime
		,@date2 											datetime
		,@todaydate 										datetime
		,@smecount1 										int
		,@casenumber 										nvarchar(max)
		,@subject_mail 										nvarchar(max)
		,@body_mail 										nvarchar(max)
		,@classification 									nvarchar(max)
		,@classificationtext 								nvarchar(max)
		,@count 											int=0
		,@caserecordid uniqueidentifier
		,@casemanager nvarchar(max)
		,@teamleader nvarchar(max)
		
		------------------------------------------------------------------------------------------------------------------
		--												Module / Instance Variables	
		------------------------------------------------------------------------------------------------------------------
		,@InstanceID_ei										uniqueidentifier	=	@instanceid_event
		,@ModuleId_ei										uniqueidentifier	=	'9458C939-B829-45D1-9A74-4204F244C47F'	--	Environment incident
		,@RecordID_ei										uniqueidentifier
		,@RecordNumber_ei									int						
		,@DV_el												datetime2(3)		

		,@InstanceId_act									uniqueidentifier	=	'CD86F2E0-EF09-4BD3-A159-C2E47D41D514'
		,@ModuleID_act										uniqueidentifier	=	'EAA35FA1-8389-4D78-B97B-797D8BB9DAD0'	--	Control Self Assessment	
		,@RecordId_act										uniqueidentifier	=	@recordid_event

		------------------------------------------------------------------------------------------------------------------
		--												Module Definition Variables
		------------------------------------------------------------------------------------------------------------------
		,@ModDefId_ei_act_ActionECD							uniqueidentifier	=	'A1A7A250-4916-472D-A6A5-CDA980F5DA52'	-- Action (ECD)
		,@ModDefId_ei_act_Action							uniqueidentifier	=	'D40C4940-36C0-4B3E-AFD3-56C98396E168'
		,@ModDefId_ei_act_ResponsiblePerson					uniqueidentifier	=	'7854D003-23E6-4A2E-AF2E-357C965FA684'	-- Responsible person

		------------------------------------------------------------------------------------------------------------------
		--												Source variables
		------------------------------------------------------------------------------------------------------------------
		,@SrcId_UserList									uniqueidentifier	=	'7BFF7361-A659-4C00-999F-63B5ADD09F01'	-- User list		
/*	=============================================================================================================================================================
															Custom Variable & Table Declarations - END
	=============================================================================================================================================================	*/
	
	SET QUOTED_IDENTIFIER ON
	set @fromAddress=(select email from [iso_core].[t_user] us where id=@sessionuserid) --)
	
	DROP TABLE IF EXISTS #tempdecision
	create table #tempdecision	
	( 
		recordid											uniqueidentifier
		,deadlinedate										datetime
		,beforedays											datetime
		,id int identity(1,1)
	)

	insert 
		#tempdecision(recordid,	deadlinedate)
	select 
		m1.id
		,m1_d1.value_datetime
	from 
		iso_trans.t_module									m1
	join
		iso_trans.t_module_data								m1_d1	on m1_d1.recordid = m1.id	and m1_d1.moduledefinitionid = @ModDefId_ei_act_ActionECD  
	where	
		m1.instanceid = @instanceid_event

	set @cases=(select count(id) from #tempdecision)
	set @todaydate=getdate()
	print getdate() 

	while @counter<=@cases
	begin
		set @date2=(select deadlinedate from #tempdecision where id=@counter)
		set @date2=DATEADD(Day, 0, @date2)
		set @date1=DATEADD(Day, 7, @date2)
		set @count=0
		
		WHILE  @date2 < @date1
		BEGIN
			SELECT @sunday = CASE WHEN DATENAME(dw, @date2) = 'Sunday' THEN 1 ELSE 0 END
			SELECT @saturday = CASE WHEN DATENAME(dw, @date2) = 'Saturday' THEN 1 ELSE 0 END
			
			IF(@sunday = 0)
			BEGIN 
				IF(@saturday = 0)
				BEGIN
					 SET @count = @count+1
				END
			END
			
			SET @date2 = DATEADD(Day, 1, @date2)
			SET @sunday = 0
			SET @saturday = 0
		
		END
		
		SET @sunday = 0
		SET @saturday = 0

		/*  
			----------------------------------
			-- Uncomment if exclude weekend --
			----------------------------------
		
		WHILE @count < 7
		BEGIN 
			SET @date1 = DATEADD(Day,1,@date1)
		
			SELECT @sunday = CASE WHEN DATENAME(dw, @date1) = 'Sunday' THEN 1 ELSE 0 END
			SELECT @saturday = CASE WHEN DATENAME(dw, @date1) = 'Saturday' THEN 1 ELSE 0 END

			IF(@sunday = 0 )
			BEGIN 
				IF(@saturday = 0)
				BEGIN
					SET @count = @count+1
				END
			END

			SET @sunday = 0
			SET @saturday = 0

		END
		*/

		update #tempdecision set beforedays=@date1 where id=@counter

		set @counter=@counter+1
	end

/*	=============================================================================================================================================================
	MODIFY:													ADD YOUR NOTIFICATION CODE HERE - START						
	=============================================================================================================================================================	*/
	
	DROP TABLE IF EXISTS #tempNotification
	create table #tempNotification(recordid uniqueidentifier,deadlinedate datetime,beforedays datetime, id int identity(1,1))

	insert #tempNotification(recordid ,deadlinedate ,beforedays)
	select recordid,deadlinedate,beforedays from #tempdecision where CAST(beforedays AS DATE) = CAST(@todaydate AS DATE)
	
	set @cases=(select count(id) from #tempNotification)
	set @counter=1

	while @counter<=@cases
	begin 
		set @caserecordid=(select recordid from #tempNotification where id=@counter)
		set @date2=(select FORMAT (deadlinedate, 'dd MMMM yyyy') from #tempNotification where id=@counter)

		DROP TABLE IF EXISTS #tempt
		create table #tempt(email nvarchar(max),username nvarchar(max),userrole nvarchar(max))
	
		insert into 
			#tempt(email,username,userrole)
		SELECT 
			distinct 
			b.email
			,dr1.value_nvarchar + ' ' + dr2.value_nvarchar as username
			,'Teamlead'
		FROM  
			[iso_trans].[t_module]							a1  
		left join 
			[iso_trans].[t_module_data]						a50		on	a1.id = a50.recordid and a50.moduledefinitionid	= @ModDefId_ei_act_ResponsiblePerson
		left join 
			[iso_trans].[t_source_item_text]				a60		on a50.value_uniqueidentifier=a60.sourceitemid and a60.sourceid = @SrcId_UserList
		left join 
			[iso_core].[t_user_security]					a		on a50.value_uniqueidentifier=a.userid
		left join 
			[iso_core].[t_user]								b		on a.userid = b.id
		left join 
			[iso_core].[t_user_group_translation]			c		on c.usergroupid = a.usergroupid
		left join 
			[iso_core].[t_user_display]						d		on d.userid = a.userid
		left join 
			[iso_core].[t_user_definition]					dr		on a.userid = dr.userid and dr.usertemplateid = '8B10CE85-1056-48E7-952D-6F51D1A446E2'
		left join 
			[iso_core].[t_user_definition]					dr1		on a.userid = dr1.userid and dr1.usertemplateid = '38AB8B84-24FF-47F4-BB63-F7C20F413AD6'
		left join 
			[iso_core].[t_user_definition]					dr2		on a.userid = dr2.userid and dr2.usertemplateid = 'A834E5ED-A31D-4D48-888C-DBB75830CDE6'
		where 
			dr1.value_nvarchar + ' ' + dr2.value_nvarchar = a60.display 
		and 
			a1.id=@caserecordid
  
		--	set @back_tolink = 'https://forensics-qa.sasol.com/default.aspx?link='+(select Replace([iso_core].fn_base64encode(Concat('m|',rt.instanceid,'|e|',rt.id)),'=','%3d') as link from iso_trans.t_7939855C_1D7E_4741_A6ED_C8A45C0F27E6 rt where rt.id=@caserecordid)

		set @classificationtext='Confidential: '
		
		if @classification='Legally privileged'
		begin
			set @classificationtext='Legally Priviled and Confidential: '
		end
		if @classification='Confidential'
		begin
			set @classificationtext='Confidential: '
		end

		SELECT @smecount1 = count(email) from #tempt 
		
		set @i=1
		While @i <= @smecount1
		BEGIN

			;WITH Temp AS (
				SELECT username,email,userrole,Row_Number() OVER (ORDER BY username) as number from #tempt 
			)

			Select 
				@recipients=email
				,@people=username
				,@userrole=userrole 
			from 
				Temp 
			where 
				number = @i

			if @people is null 
			begin 
				set @people=''
			end
						
			set @subject_mail = @classificationtext + 'Reminder to provide Management Comments (' + @casenumber + ')'
			set @body_mail = '<div style="width: 100%;">		
				<div style="width: 100%; margin: 0 auto; background-color: white;">
				<div style="width: 100%; margin: 0;"><img style="margin: 0px; width: 100%; height: 100%;" src="https://i.ibb.co/TkqtK9B/forensiclogo.jpg" alt="" />
				<div>&nbsp;</div>
					<p style="line-height: 20.0pt;"><span style="font-size: 9.0pt; color: #033b61;font-family:Arial">Good day Colleague,</span></p>
					<p style="line-height:15.0pt;font-size:9.0pt;font-family:Arial;color:#083a5f;">Management comments on the abovementioned forensic investigation is due on  '+convert(nvarchar(max),FORMAT (@date2, 'dd MMMM yyyy'))+'.  </p>
					<p style="line-height:15.0pt;font-size:9.0pt;font-family:Arial;color:#083a5f;">According to the Case Management System, such management comments have not yet been received or captured.</p>
					<p style="line-height:15.0pt;font-size:9.0pt;font-family:Arial;color:#083a5f;">Kindly send a reminder and follow up with the relevant OME representative(s).  </p>
					<p style="line-height:15.0pt;font-size:9.0pt;font-family:Arial;color:#083a5f;">You can click on the following link to reach the incident: '+'<a href="'+@back_tolink+'"> '+@casenumber+'</a>'+'.</p>
					<p><span style="font-size: 9.0pt; color: #033b61;font-family:Arial">Kind regards, </span></p>
					<p style="font-size:9.0pt;font-family:Arial;color:#083a5f;">Forensic Services</p>
					</div>
					</div>
				</div>'	
			
			select @body_mail as body, @subject_mail as subject

			if @recipients is not null 
			begin
			
				select @recipients

				--EXEC iso_core.spe_sendmail
				--		 @sessionuserid = @sessionuserid
				--		,@sessionid = @sessionid
				--		,@proxyuserid = NULL
				--		,@profile_name = 'Info MetrixMail'
				--		,@recipients ='ronel.oosthuizen@sasol.com'--@recipients
				--		,@copy_recipients = null
				--		,@blind_copy_recipients = null
				--		,@from_address = 'system@isometrix.com'
				--		,@reply_to = NULL
				--		,@subject = @subject_mail
				--		,@body = @body_mail
				--		,@body_format = 'HTML'
				--		,@importance = 'HIGH'
				--		,@sensitivity = 'Normal'
				--		,@suppress_result = 1
				--		,@file_attachments = NULL
				
				--,@disregard_nonproduction = 0
			end
	
			set @i= @i+1
		end
		--*/
		set @counter=@counter+1
	end

/*	=============================================================================================================================================================
	MODIFY:													Add your notification code here - END
	=============================================================================================================================================================	*/
	