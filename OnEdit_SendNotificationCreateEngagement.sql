
/*****************************************************************************************/
--OnEdit - Create External Engagement record and send email

-------------------------------------------------------------------------------------------------
----these 2 parameters will be passed through from the trigger procedure -- thus will not be in event script
-------------------------------------------------------------------------------------------------
/*
	declare  
		 @recordid_event												Uniqueidentifier
		,@instanceid_event												UniqueIdentifier
		,@xml															xml

/*
Declare @userid UniqueIdentifier
select Top 1 @userid = u.id From    iso_core.t_user u inner Join iso_core.t_user_account a On a.userid = u.id And a.super = 1;
select  @userid as sessionuserid, s.id as sessionid From    iso_core.t_session s Inner Join iso_core.t_login l On l.id = s.loginid And l.userid = @userid;
*/

select
		 @recordid_event													=	(select id from iso_trans.t_module Where instanceid = N'25F26874-B7D7-4ADE-AD86-C1804B629299' And recordnumber = 69)
		,@instanceid_event													=	N'25F26874-B7D7-4ADE-AD86-C1804B629299'
		,@xml																=	N'<iso sessionuserid="A0F23DB3-E96A-4E31-9C0A-B411663FCCA0" sessionid="CA001ED8-C609-4235-A8BE-3FBD4B653FF5" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4"></iso>'
	--	*/
-------------------------------------------------------------------------------------------------
----these 2 parameters will be passed through from the trigger procedure -- thus will not be in event script
-------------------------------------------------------------------------------------------------

                                                                
        /*****************************************************************************************************/
        --This section has been inserted by the Software Engineering department in an attempt to replace 
        --the source item text view with a temporary table that contains a subset of source items used by the  
        --event. This is to prevent time-outs. 
        /*****************************************************************************************************/
        --get session details

	--	execute as user = 'IsoIntegrations'
        declare  @SessionUserId_f               uniqueidentifier        
                ,@SessionId_f                   uniqueidentifier
                ,@ProxyUserId_f                 uniqueidentifier
                ,@LanguageId_f                  uniqueidentifier;


        Select   @SessionUserId_f               = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f)
	        ,@SessionId_f     	        = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f)    
	        ,@ProxyUserId_f                 = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f)
	        ,@LanguageId_f                  = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f)
        From     
	        @xml.nodes(N'//iso') x(d);

        select  @LanguageId_f                   = isnull( @LanguageId_f, ( select languageid from iso_core.fn_inline_language(@SessionUserId_f)) );
        /*****************************************************************************************/
        --get guids used in event

        declare  @Pattern                       varchar(max)
                ,@NextPosit                     int   
                ,@EventString                   varchar(max) = N'';

        select  @EventString                    = concat(@EventString, ',' , e.script)
        from    iso_core.fn_inline_task_map (@instanceid_event, null, @LanguageId_f) e

        if object_id(N'tempdb..#GuidList') is null
                create table #GuidList   
                (
                        sourceid                uniqueidentifier
                );


        select   @Pattern       = '%[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]%'
                ,@EventString   = replace(@EventString,' - ','')
                ,@NextPosit     = patindex(@Pattern,@EventString)

        while @NextPosit > 0
        begin
                insert into #GuidList
                (
                        sourceid
                )
                select  cast(substring(@EventString,@NextPosit,36) as uniqueidentifier);

                select  @EventString    = stuff(@EventString,@NextPosit,36,'');

                select  @NextPosit      = patindex(@Pattern,@EventString)
        end;


        /*****************************************************************************************/
        --get source values

        if object_id(N'tempdb..#SourceItemTextReplace') is not null
                drop table #SourceItemTextReplace

        create table #SourceItemTextReplace
        (
                        id                             uniqueidentifier 
                        ,sq                             int identity(1,1)
                        ,sourceid                       uniqueidentifier 
                        ,sourceitemid                   uniqueidentifier 
                        ,anc_sourceitemid               uniqueidentifier 
                        ,languageid                     uniqueidentifier 
                        ,hierarchy                      hierarchyid      
                        ,display                        nvarchar(max)   collate database_default
                        ,display_full                   nvarchar(max)   collate database_default
                        ,factor                         nvarchar(max)   collate database_default
                        ,url                            nvarchar(2000)  collate database_default
                        ,isactive                       bit              
                        ,inactive_dueto_configchange    bit              
                        ,datalabel                      nvarchar(max)   collate database_default
                        ,display_full_id                nvarchar(max)   collate database_default
                        ,value_databinding              nvarchar(max)   collate database_default
                        ,rv                             rowversion       
        );

        create index ix__t_source_item_text_temp__sourceid_sourceitemid
                        on #SourceItemTextReplace(sourceid, sourceitemid);

        declare @TvpSourceItem                 iso_core.tt_source_item_data;

        insert into @TvpSourceItem
        (
                        sourceid
                ,sourceitemid
        )

        /*Add sources from current module
        select   sp.sourceid
                ,dp.value_uniqueidentifier
        from    iso_trans.t_module m
        inner join
                iso_trans.v_module_data dp
        on      dp.recordid                     = m.id
        and     m.instanceid                    = @instanceid_event
        and     m.id                            = @recordid_event
        inner join
                iso_core.t_module_definition sp
        on      dp.moduledefinitionid           = sp.id
        and     sp.sourceid                     is not null

        union
                */
        /*Add sources from sub-modules
        select   sc.sourceid
                ,dc.value_uniqueidentifier
        from    iso_trans.t_module m      
        inner join
                iso_trans.t_module_ancestor a
        on      m.id                            = a.recordid
        and     a.anc_instanceid                = @instanceid_event
        and     a.anc_recordid                  = @recordid_event
        inner join
                iso_trans.v_module_data dc
        on      dc.recordid                     = a.recordid
        inner join
                iso_core.t_module_definition sc
        on      dc.moduledefinitionid           = sc.id
        and     sc.sourceid                     is not null

        union   */

        /*Add sources from event guids*/
        select   distinct s.id
                ,null
        from    #GuidList g      
        inner join
                iso_core.t_source s
        on      s.id                            = g.sourceid
        ;  
                                                  
        exec  iso_core.LoadSourceItemText 
                 @SessionUserId                 = @SessionUserId_f
                ,@SessionId                     = @SessionId_f    
                ,@ProxyUserId                   = @ProxyUserId_f  
                ,@LanguageId                    = @LanguageId_f   
                ,@TvpSourceItem                 = @TvpSourceItem

       


/* Updates
Updates from Teck

U1	- Gerel Tumenbayar

*/


Declare  
	 @sessionuserid															Uniqueidentifier
	,@sessionid																Uniqueidentifier
	,@proxyuserid															UniqueIdentifier
	,@languageid															Uniqueidentifier
	,@tvp_item																iso_trans.tt_spe_module_data_item
	,@tvp_item_data															iso_trans.tt_spe_module_data_item_data
	,@tvp_item_ancestor														iso_trans.tt_spe_module_data_item_ancestor
	,@tvp_item_checklist													iso_trans.tt_spe_module_data_item_checklist
	,@debug																	Int

Select 
	@debug																	=	0  --If 1 Then Show Debug Info else if 0 then run script

-----------------------------------------------------------------------------------------------
--ASSIGN PARAMS & INSERT INTO TEMP TABLES
-----------------------------------------------------------------------------------------------
-- shred xml
Select   
	 @sessionuserid															=	(Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f) -- N'B1F23DB3-E96A-4E31-9C0A-B411663FCCA0'--
	,@sessionid																=	(Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f)
	,@proxyuserid															=	(Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f)
From     
	@xml.nodes(N'//iso') x(d);

-- this will set the languageid to the language sent in, if not found it uses the default language for the user
Select   
	@languageid																=	IsNull
																				(
																					(    
																						Select Top 1 (Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f) From @xml.nodes(N'//iso') x(d)
																					)
																					,
																					(     
																						Select  l.languageid From iso_core.fn_inline_language(@sessionuserid) l 
																					)
																				);

/***********************************************************************************************************************/
------------------------------------DECLARATION OF ANY USER DEFINED SOURCE ITEM------------------------------------------							
/***********************************************************************************************************************/

--/*

Declare
	@src_em_IncidentType_CustomerComplaints UniqueIdentifier='cf47780c-5127-4c11-97cd-f3d6cb542990'
	

/***********************************************************************************************************************/
------------------------------------DECLARATION OF ANY USER DEFINED SOURCE ITEM------------------------------------------							
/***********************************************************************************************************************/

/***********************************************************************************************************************/
------------------------------------DECLARATION OF ANY CUSTOM VARIABLES---------------------------------------------							
/***********************************************************************************************************************/
Declare
	 @xml_insert															Xml
	
	/* acronyms */
	--em	--Event Manager
	--eso	--Event Sign Off --Event Manager
	--emca	--Event Manager - Control Analysis

	--rm	--Risk Management
	--ra	--Risk Assessment --Risk Management
	--rac	--Risk Assessment - Controls
	/* acronyms */

	/*---- module info ----*/
	,@em_instanceid															Uniqueidentifier	=	N'B6196CB4-4610-463D-9D54-7B18E614025F'
	,@em_moduleid															Uniqueidentifier
	,@em_recordid															Uniqueidentifier	=	N'C5B47379-8CEB-4A4E-A629-D2DA349D0E8D'
	,@em_recordnumber														Int
	,@em_dv																	DateTime2(3)

	,@ecc_instanceid														UniqueIdentifier	=	@instanceid_event	-- Customer Communication
	,@ecc_recordid															UniqueIdentifier	=	@recordid_event	-- Customer Communication
	
	--,@ecc_moduleid															UniqueIdentifier	=	@recordid_event	-- Customer Communication
	
	

																																			   
	,@eng_instanceid														UniqueIDENTIFIER	=	N'693F051B-BD01-4FE3-B457-E1E13354A955'
	,@eng_moduleid															UniqueIDENTIFIER	=	N'355F8316-A7CF-4078-8ED6-D4982454528C'
	
	
	/*---- module info ----*/																												   
																																			   
	/*---- module definition info ----*/																									   
																																			   
	,@moddef_em_eventinvestigationstatus									UniqueIdentifier	=	N'61A17BC2-21A9-463E-ADB9-536DCCAFCF4B'	-- Event investigation status				Src: (dropdown)			56F967F8-528F-4B40-97FB-307278A4CEE2	user_defined_source		Incident status	
	,@moddef_em_sectionwhereeventoccured									UniqueIdentifier	=	N'8FC01D3C-93D7-4570-BAEA-765533CDCB75'	-- Section where event occurred				Src: (dropdown)			CCBF511A-4701-4AE2-8C41-17AC3CC1900E	system_source			LevelList
	,@moddef_em_incidenttitle												UniqueIdentifier	=	N'E9C32F4B-AB3C-4ABB-B8E6-E5D5E34F139B'	-- Section where event occurred		
	,@moddef_em_incidentDESCRIPTION											UniqueIdentifier	=	N'E887FEB2-18C9-444E-A023-B05D5F08BC28'	--Declaration
	,@moddef_em_loggedinuser												UniqueIdentifier	=	N'63D77354-5273-46C9-B28A-CDFCA7E19D8D'	--Logged in user							Src: (dropdown)			7BFF7361-A659-4C00-999F-63B5ADD09F01	system_source			UserList
	,@moddef_em_customername												UniqueIdentifier	=	N'A024CBB1-5C55-4712-9ED5-A405706799EB'	
	,@moddef_em_responsetocustomer											UniqueIdentifier	=   N'D84E0392-80F1-4D36-8D2B-3C3CD5326B92'
	,@moddef_em_communicationgroup											UniqueIdentifier	=   N'83BFE606-89C8-4C17-9F14-BCE21B15BE39'--	prod different
	,@moddef_em_customerEmployee											UniqueIdentifier	=   N'4B29AFBA-E0AE-450C-9E07-621A10C8F599'
	,@moddef_em_customerEmployee2											UniqueIdentifier	=   N'020D63C2-CFD9-43B5-86F9-6588CF59D470'


	,@moddef_ecc_customer													UniqueIdentifier	=	N'C1F04E52-AF83-43C6-A0FF-0CFA2902EA00'	--Responsible Person						Src: (dropdown)			7BFF7361-A659-4C00-999F-63B5ADD09F01	system_source			UserList
	,@moddef_ecc_subject													UniqueIdentifier	=	N'0E4D16A8-8BAB-4436-BAE7-E623801296A6'	--
	,@moddef_ecc_emailbody													UniqueIdentifier	=	N'F7BB52A3-3574-4804-BA41-5B993A6CC28F'	--							Src: (dropdown)			982C68A5-D0E1-4F4B-BDD6-79A28C7962C5	user_defined_source		Event Sign Off Stage
	,@moddef_ecc_approved													UniqueIdentifier	=	N'C86E9A51-A667-44EE-81E5-755F655ED619'	--							Src: (dropdown)			982C68A5-D0E1-4F4B-BDD6-79A28C7962C5	user_defined_source		Event Sign Off Stage
	,@moddef_ecc_responsibleperson											UniqueIdentifier	=	N'880804DF-0DCF-4464-87DC-43262C8E6591'	--							Src: (dropdown)			982C68A5-D0E1-4F4B-BDD6-79A28C7962C5	user_defined_source		Event Sign Off Stage
	,@moddef_ecc_communicationgroup											UniqueIdentifier	=	N'87A204D9-8CB8-4CED-A197-AFB7C3E7028E'	--							Src: (dropdown)			982C68A5-D0E1-4F4B-BDD6-79A28C7962C5	user_defined_source		Event Sign Off Stage
				--** additional Emial address
	,@ModDefId_ecc_AdditionEmailAddresses									UniqueIdentifier	=	'3A27EC18-6BE0-4746-BA2F-8A691D42F332'	--Addition email addresses		Ctrl Type: (textbox_nvarchar)


	,@moddef_eng_title														UniqueIdentifier	=	N'367E40D2-1918-43A6-900E-BD392E677916'	--Responsible Person Prod dif						Src: (dropdown)			7BFF7361-A659-4C00-999F-63B5ADD09F01	system_source			UserList
	,@moddef_eng_date														UniqueIdentifier	=	N'C66122C3-C08A-45D5-970D-03F914ACDEF6'	--Prod dif
	,@moddef_eng_emailbody													UniqueIdentifier	=	N'447A0C59-9860-47BB-B91E-3BFC76CFAD44'	--Prod dif					Src: (dropdown)			982C68A5-D0E1-4F4B-BDD6-79A28C7962C5	user_defined_source		Event Sign Off Stage
	
	
	
	/*--- sourceid definition info ---*/
	
	,@sourceid_Businessunit													UniqueIdentifier	=	N'CCBF511A-4701-4AE2-8C41-17AC3CC1900E'
	,@sourceid_customername													UniqueIdentifier	=	N'0727EA2E-17C9-42CD-B625-5D74F496680A'	
	/*--- sourceid definition info ---*/


	/*email */
declare
	@Contents nvarchar(max)
	,@Email_Body nvarchar(max)
	,@recipients nvarchar(max)
	,@copy_recipients nvarchar(max)
	,@Subject nvarchar(max)
	/*email */
Declare
	 @id_em_sectionwhereeventoccured										UniqueIdentifier
	,@id_em_customername   													UniqueIdentifier
	,@id_em_eventinvestigationstatus										UniqueIdentifier
	,@txt_em_incidenttitle													NVarchar(Max)
	,@txt_em_incidentDESCRIPTION											NVarchar(Max)
	,@bit_em_responsetocustomer												bit
	,@id_em_communicationgroup												UniqueIdentifier
	,@id_em_loggedinuser													UniqueIdentifier
	,@id_em_customerEmployee												UniqueIdentifier
	,@id_em_customerEmployee2												UniqueIdentifier


	,@id_ecc_customer														UniqueIdentifier
	,@txt_ecc_subject														NVarchar(Max)
	,@txt_ecc_body															NVarchar(Max)
	,@id_ecc_responsibleperson												UniqueIdentifier
	,@bit_ecc_approved														Bit
	,@id_ecc_verifier														UniqueIdentifier
	,@id_ecc_loggedinperson													UniqueIdentifier
	,@id_ecc_communicationgroup													UniqueIdentifier
	,@txt_ecc_AdditionEmailAddresses										NVarchar(Max)

	,@id_em_customername_prv   												UniqueIdentifier
	,@bit_em_responsetocustomer_prv											bit
	,@id_em_communicationgroup_prv											UniqueIdentifier
	,@id_ecc_customer_prv													UniqueIdentifier
	,@id_ecc_responsibleperson_prv											UniqueIdentifier
	,@bit_ecc_approved_prv													Bit
	,@txt_ecc_subject_prv													NVarchar(Max)
	,@txt_ecc_body_prv														NVarchar(Max)

	,@dt_ecc_date															Datetime
	,@id_si_email_rtID														UniqueIdentifier
	,@txt_Si_Email															varchar(max)

	
Declare
	 @rowno																	Int	=0

	/*---- module info ----*/

/* Temporary Tables to used for Inerting Into TVP / XML */

Declare
	@datatable																Table
	(																		
		id																	Int Identity(1, 1)	
		,referenceid														UniqueIdentifier								
		,instanceid															UniqueIdentifier
		,moduleid															UniqueIdentifier
		,recordid															UniqueIdentifier
		,recordnumber														Int
		,dv																	DateTime2(3)
		,rowno																Int			
		,anc_referenceid													UniqueIdentifier		
		,anc_instanceid														UniqueIdentifier
		,anc_recordid														UniqueIdentifier
		,anc_recordnumber													Int
		,anc_rowno															Int
		,moduledefinitionid													UniqueIdentifier
		,value																NVarChar(Max)
		,hierarchy_level													Int
	)																		
																			



/* Temporary Tables to used for Inerting Into TVP / XML */


/***********************************************************************************************************************/
------------------------------------DECLARATION OF ANY CUSTOM VARIABLES---------------------------------------------							
/***********************************************************************************************************************/


Select
	@em_moduleid															=	mi.moduleid					--Get ModuleID of current instance
From
	iso_core.t_module_instance	mi
Where
	mi.id																	=	@em_instanceid;

	
Select
	@em_recordnumber														=	rt.recordnumber
	,@em_dv																	=	rt.dv	
	--,@id_em_eventinvestigationstatus										=	rdt0.value_uniqueidentifier
	,@id_em_sectionwhereeventoccured										=	rdt1.value_uniqueidentifier
	--,@id_em_customername   													=	rdt2.value_uniqueidentifier
	--,@txt_em_incidenttitle													=	rdt3.value_nvarchar
	--,@txt_em_incidentDESCRIPTION											=	rdt4.value_nvarchar
	,@bit_em_responsetocustomer												=	IsNull(rdt5.value_bit,0)
	--,@id_em_communicationgroup												=	rdt6.value_uniqueidentifier	
	--,@id_em_loggedinuser													=	rdt7.value_uniqueidentifier
	,@id_em_customerEmployee												=	rdt7.value_uniqueidentifier
	,@id_em_customerEmployee2												=	rdt8.value_uniqueidentifier
	,@id_si_email_rtID														=	rt.id
From
	iso_trans.t_module											rt
	/*Left Join iso_trans.v_module_data							rdt0		On	rdt0.recordid				=	rt.id
																			And	rdt0.moduledefinitionid		=	@moddef_em_eventinvestigationstatus*/
	Left Join iso_trans.v_module_data							rdt1		On	rdt1.recordid				=	rt.id
																			And	rdt1.moduledefinitionid		=	@moddef_em_sectionwhereeventoccured
	
	Left Join iso_trans.v_module_data							rdt5		On	rdt5.recordid				=	rt.id
																			And	rdt5.moduledefinitionid		=	@moddef_em_responsetocustomer

	Left Join iso_trans.v_module_data							rdt7		On	rdt7.recordid				=	rt.id
																			And	rdt7.moduledefinitionid		=	@moddef_em_customerEmployee
	Left Join iso_trans.v_module_data							rdt8		On	rdt8.recordid				=	rt.id
																			And	rdt8.moduledefinitionid		=	@moddef_em_customerEmployee2
	join iso_trans.t_module_ancestor an on rt.id=an.anc_recordid 
	where
	rt.instanceid															=	@em_instanceid
And	 an.recordid																	=	@recordid_event;


/*
Get email for the stakeholder from the customer communication and the email from the stakeholder individual
*/
select		
		@txt_Si_Email					=			md.value_nvarchar
from
iso_trans.t_module						m
inner join 
			iso_trans.t_module_data		md		
on			md.recordid					=			m.id
inner join 
			iso_trans.t_module_data		md1 
on			md1.moduledefinitionid		=			'D8CB9EEA-1004-49F5-B512-47BBA24A20E7'
where		md.moduledefinitionid		=			'D6050013-0413-45E9-87EB-942CD2CF9BA7'
and			md1.recordid				=			@id_si_email_rtID
and			md1.value_uniqueidentifier  =			md.recordid




Select top (1)
	@id_ecc_loggedinperson													=	@sessionuserid--rdt7.value_uniqueidentifier
	,@id_ecc_customer														=	rdt0.value_uniqueidentifier
	,@id_ecc_responsibleperson												=	rdt1.value_uniqueidentifier
	,@txt_ecc_subject														=	rdt2.value_nvarchar
	,@txt_ecc_body															=	rdt3.value_nvarchar
	,@dt_ecc_date															=	getdate()
	,@id_ecc_communicationgroup												=	rdt4.value_uniqueidentifier
	,@bit_ecc_approved														=	IsNull(rdt5.value_bit,0)
	
From
	iso_trans.t_module											rt
	Left Join iso_trans.v_module_data							rdt0		On	rdt0.recordid				=	rt.id
																			And	rdt0.moduledefinitionid		=	@moddef_ecc_customer
	Left Join iso_trans.v_module_data							rdt1		On	rdt1.recordid				=	rt.id
																			And	rdt1.moduledefinitionid		=	@moddef_ecc_responsibleperson
	Left Join iso_trans.v_module_data							rdt2		On	rdt2.recordid				=	rt.id
																			And	rdt2.moduledefinitionid		=	@moddef_ecc_subject
	Left Join iso_trans.v_module_data							rdt3		On	rdt3.recordid				=	rt.id
																			And	rdt3.moduledefinitionid		=	@moddef_ecc_emailbody
	Left Join iso_trans.v_module_data							rdt4		On	rdt4.recordid				=	rt.id
																			And	rdt4.moduledefinitionid		=	@moddef_ecc_communicationgroup
	Left Join iso_trans.v_module_data							rdt5		On	rdt5.recordid				=	rt.id
																			And	rdt5.moduledefinitionid		=	@moddef_ecc_approved
	/*Left Join iso_trans.v_module_data							rdt7		On	rdt7.recordid				=	rt.id
																			And	rdt7.moduledefinitionid		=	@moddef_ecc_loggedinperson*/
	
	where
	rt.instanceid															=	@ecc_instanceid
And	 rt.id																	=	@recordid_event;

select  top (1)
@txt_ecc_AdditionEmailAddresses										=	rdt.value_nvarchar
From
	iso_trans.t_module_ancestor an 
	Inner join
		iso_trans.t_module											rt			On an.recordid=rt.id 

	inner Join iso_trans.t_module_data								rdt			On rdt.recordid				=	rt.id
																				And rdt.moduledefinitionid		=	@ModDefId_ecc_AdditionEmailAddresses 
	where
	rt.instanceid															=	@ecc_instanceid
And	 an.recordid																	=	@recordid_event;




/**** Previous Values - Begin ****/
Select Top(1)
	@bit_ecc_approved_prv												=	IsNull(rdt0.value_bit,0)
From
	iso_trans.t_module											rt
	Join iso_trans.t_module_data_audit							rdt0		On	rdt0.recordid			=	rt.id
																			And	rdt0.moduledefinitionid	=	@moddef_ecc_approved
																			And	rdt0.dv					<>	rt.dv
--																			And rdt0.operationid		=	N'C33C0A9A-2CC7-463D-9F42-A9DD100D4FDC'
Where
	rt.id																	=	@recordid_event
And	rt.instanceid															=	@ecc_instanceid
Order By 
	rdt0.dt	Desc, rdt0.dv Desc;


/**** Previous Values - End ****/


/* Build Controls / Findings */
If	--@id_em_eventinvestigationstatus												=	@src_incidentstatus_underinvestigation
--And @id_em_investigationtype													In	(@src_investigationtype_mini, @src_investigationtype_full,@src_investigationtype_rcat,@src_investigationtype_why)		--U2 Extra filters @src_investigationtype_rcat,@src_investigationtype_why
--And	
@bit_ecc_approved															=1
--And @txt_em_incidenttitle															Is Not Null
And	(
		(
			@bit_ecc_approved_prv												<>1
		and	@bit_ecc_approved_prv											<>	@bit_ecc_approved	
	)
	and @bit_em_responsetocustomer=1

	)
Begin
 print 'approved';
	
	/**********************************Send email to Customer, verifier, communication group*****************************************/

	/*
	select distinct sec.UserId from iso_trans.t_module_data cg 
	join iso_core.UserSecurity sec on sec.UserGroupId=cg.value_uniqueidentifier
	join iso_core.LevelView lv on sec.LevelViewId=lv.id and lv.IsActive=1 and lv.levelid=@id_em_sectionwhereeventoccured
	join iso_core.t_user u on sec.UserId=u.id and u.state_visible_id='7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'	
	where cg.recordid=@id_ecc_communicationgroup and cg.moduledefinitionid='80FB7989-C47F-492F-9DCB-8F00781390DE'*/
	

select @Contents = replace(replace(@txt_ecc_body,'*','<br><br>'),'.','.<br><br>') --@txt_ecc_body/*(	select 
					--	(select  @txt_ecc_body as td for xml path(''), type)
						--,(select  FirstName as td for xml path(''), type)
						--,(select  ErrorMessage as td for xml path(''), type) 
				--	
				--	for xml path('')
			--	)*/
		Select @recipients= value_nvarchar from iso_trans.t_module_data where recordid=@id_ecc_customer and moduledefinitionid='E95B004E-1283-4AD5-85C0-2AA11196F34D';
		 select @recipients=@recipients+'; '+email			 from iso_core.t_user where id=@id_ecc_responsibleperson;


		Select
			@Email_Body			=	concat(N'<html>
										<head>
									<title></title>
									<style type="text/css">
										table, th, td {
													  border: 1px solid black;
													}
											table {
											  border-collapse: collapse;
											}
									</style>
									</head> 
									<body>
									<font face="calibri" size="3" color="black">
																
																		
									<tr><p><em>',@Contents,'</em></p></tr>
									</body>
									</html>   
									')
	
			Select  
			 @Subject		= @txt_ecc_subject
			 select @copy_recipients=email
			 from iso_core.t_user where id=@id_ecc_loggedinperson;
			 Select @copy_recipients=@copy_recipients+'; '+value_nvarchar from iso_trans.t_module_data where recordid=@id_em_customerEmployee and moduledefinitionid='D6050013-0413-45E9-87EB-942CD2CF9BA7';
			 Select @copy_recipients=@copy_recipients+'; '+value_nvarchar from iso_trans.t_module_data where recordid=@id_em_customerEmployee2 and moduledefinitionid='D6050013-0413-45E9-87EB-942CD2CF9BA7';
			  if @txt_ecc_AdditionEmailAddresses is not null
			 begin
			 Select @copy_recipients=@copy_recipients+'; '+@txt_ecc_AdditionEmailAddresses;
			end	
			 if @txt_Si_Email is not null
			 begin
			 Select @copy_recipients=@copy_recipients+'; '+@txt_Si_Email;
			end	



			 --Select @copy_recipients=@copy_recipients+'; '+@txt_ecc_AdditionEmailAddresses;
			 --Select @copy_recipients=@copy_recipients+'; '+@txt_Si_Email;
			 /*select @copy_recipients=@copy_recipients+'; '
			 from iso_core.t_user where id=@id_em_customerEmployee;
			 select @copy_recipients=@copy_recipients+'; '
			 from iso_core.t_user where id=@id_em_customerEmployee2;*/
			 select @copy_recipients=@copy_recipients+'; '+email
			 from iso_core.t_user where id=@id_ecc_responsibleperson;


			 --select @copy_recipients
			 --return
			 
			--,@EmailAddress	= 'gerel.tumenbayar@isometrix.com'	
		
		exec iso_core.[spe_sendmail]
		         @sessionid														 =	@sessionid
		        ,@sessionuserid													 =	@sessionuserid
		        ,@proxyuserid													 =	@proxyuserid
		        ,@profile_name													 =	'Koole'
		        ,@recipients													 =	@recipients
		        ,@copy_recipients												 =	@copy_recipients
		       --,@blind_copy_recipients											 =	null
		        ,@subject														 =	@Subject
		        ,@body															 =	@Email_Body
		        ,@body_format													 =	'HTML'
		        ,@importance													 =	'Normal'
		        --,@suppress_result												 =	1






	end--			return;

	--return
	
	Insert Into @datatable				
	(						
		 instanceid			
		,moduleid			
		,recordid			
		,recordnumber		
		,dv					
		,rowno				
		,anc_instanceid		
		,anc_recordid		
		,anc_recordnumber	
		,anc_rowno			
		,moduledefinitionid	
		,value				
		,hierarchy_level	
	)
	Select distinct
		@eng_instanceid
		,@eng_moduleid	
		,null
		,0
		,null
		,1
		,@em_instanceid
		,an.anc_recordid
		,an.anc_recordnumber
		,null
		,x.id
		,case	x.id	
					when	@moddef_eng_title					then	cast(@txt_ecc_subject as varchar(max))						
					when	@moddef_eng_emailbody					then	cast(@txt_ecc_body	as varchar(max))	
		end	[Value] 	
		,1

	From		
		iso_trans.t_module m
		join iso_trans.t_module_ancestor an on m.id=an.recordid and an.recordid=@recordid_event and an.anc_instanceid=@em_instanceid
	cross apply 
			iso_core.t_module_definition x
	where	x.id in (	@moddef_eng_title
						--,@moddef_eng_date
						,@moddef_eng_emailbody	
				) ;
	insert Into @datatable				
	(						
		 instanceid			
		,moduleid			
		,recordid			
		,recordnumber		
		,dv					
		,rowno				
		,anc_instanceid		
		,anc_recordid		
		,anc_recordnumber	
		,anc_rowno			
		,moduledefinitionid	
		,value				
		,hierarchy_level	
	)
	Select distinct
		@eng_instanceid
		,@eng_moduleid	
		,null
		,0
		,null
		,1
		,@em_instanceid
		,an.anc_recordid
		,an.anc_recordnumber
		,null
		,@moddef_eng_date
		,@dt_ecc_date	
		,1

	From		
		iso_trans.t_module m
		join iso_trans.t_module_ancestor an on m.id=an.recordid and an.recordid=@recordid_event and an.anc_instanceid=@em_instanceid;
	
	
--End

--Update Hidden Consiquence Class
Select
	@rowno = IsNull(Max(rowno) + 1, 1)
From
	@datatable
	
/***********************************************************************************************************************/
------------------------------------INSERTION OF DATA INTO TVP TABLES---------------------------------------------							
/***********************************************************************************************************************/

Insert Into @tvp_item 
(
	id
	,moduleid
	,instanceid
	,processflowid
	,recordnumber
	,dv
	,row
	,skipevent
	,eventinstanceid
	,eventrecordid
	,checkliststatusid
)
Select Distinct
	recordid
	,moduleid
	,instanceid
	,null
	,recordnumber
	,dv
	,rowno
	,1
	,@instanceid_event
	,@recordid_event
	,null
From
	@datatable

Insert Into @tvp_item_data 
(
	id
	,moduledefinitionid
	,identifier
	,isurl
	,hyperlink_title
	,value
	,hierarchy_level
	,languageid
	,fileid
	,fileid_secondary
	,row
)
Select
	null
	,moduledefinitionid
	,null
	,0
	,null
	,value				--IsNull(value,N'')
	,hierarchy_level
	,null
	,null
	,null
	,rowno
From
	@datatable

Insert Into @tvp_item_ancestor 
(
	id
	,anc_instanceid
	,anc_recordid
	,anc_recordnumber
	,anc_questionid
	,row
	,anc_row
)
Select Distinct
	null
	,anc_instanceid
	,anc_recordid
	,anc_recordnumber
	,null
	,rowno
	,anc_rowno
From
	@datatable


If (Select Count(*) From @tvp_item) > 0
Begin			

	If @debug = 1
	Begin

		Select 
			@xml_insert							=	(
													Select
														@sessionuserid										As N'@sessionuserid'
														,@sessionid											As N'@sessionid'
														,IsNull(Cast(@proxyuserid As NVarChar(100)),N'')	As N'@proxyuserid'
														,@languageid										As N'@languageid'
														,(
															Select 
																h.id											As	N'@id'
																,h.moduleid										As	N'@moduleid'
																,h.instanceid									As	N'@instanceid'
																,h.processflowid								As	N'@processflowid'
																,h.recordnumber									As	N'@recordnumber'
																,h.dv											As	N'@dv'
																,h.skipevent									As	N'@skipevent'
																,h.eventinstanceid								As	N'@eventinstanceid'
																,h.eventrecordid								As	N'@eventrecordid'
																,h.checkliststatusid							As	N'@checkliststatusid'
																,h.row										As	N'@row'
																,(
																	Select
																		(
																		Select Distinct
																			d.id								As	N'@id'
																			,d.moduledefinitionid				As	N'@moduledefinitionid'
																			,d.identifier						As	N'@identifier'
																			,d.languageid						As	N'@languageid'
																			,d.value							As	N'@value'
																			,d.hierarchy_level					As	N'@hierarchy_level'
																			,d.isurl							As	N'@isurl'
																			,d.row								As	N'@row'
																			,d.fileid							As	N'@fileid'
																			,d.fileid_secondary					As	N'@fileid_secondary'
																			,d.hyperlink_title					As	N'@hyperlink_title'
																		From
																			@tvp_item_data		d
																		Where
																			d.row								=	h.row
																		For Xml Path(N'item'), Type
																		)
																	For Xml Path(N'data'), Type
																	)
																,(
																	Select
																		(
																		Select
																			anc.id								As	N'@id'
																			,anc.anc_instanceid					As	N'@instanceid'
																			,anc.anc_recordid					As	N'@recordid'
																			,anc.anc_recordnumber				As	N'@recordnumber'
																			,anc.anc_questionid					As	N'@anc_questionid'
																			,anc.row							As	N'@row'
																			,anc.anc_row						As	N'@anc_row'
																		From
																			@tvp_item_ancestor anc
																		Where
																			anc.row								=	h.row
																		For Xml Path(N'item'), Type
																		)
																	For Xml Path(N'ancestor'), Type
																	)
															From 
																@tvp_item  h
															For Xml Path(N'item'), Type
															)
													For Xml Path(N'iso'), Type
													)
													Option (Recompile)
	
		Select @xml_insert
		SELECT             *        FROM @tvp_item;
        SELECT             *        FROM @tvp_item_data;
        SELECT             *        FROM @tvp_item_ancestor;
		
	End
	Else
	Begin
	  
	--	Begin Tran
		--SELECT             *        FROM @tvp_item;
      -- SELECT             *        FROM @tvp_item_data;
       -- SELECT             *        FROM @tvp_item_ancestor;

		Exec iso_trans.spe_module_data_tvp
			@input_sessionuserid                    = @sessionuserid
			,@input_sessionid                       = @sessionid
			,@input_proxyuserid                     = @proxyuserid
			,@input_languageid                      = @languageid
			,@tvp_item                              = @tvp_item
			,@tvp_item_data                         = @tvp_item_data
			,@tvp_item_ancestor                     = @tvp_item_ancestor
			,@tvp_item_checklist                    = @tvp_item_checklist


			--delete                   FROM @tvp_item;
			--delete                    FROM @tvp_item_data;
			--delete                    FROM  @tvp_item_ancestor;
	--	Rollback Tran

	End
	
End






