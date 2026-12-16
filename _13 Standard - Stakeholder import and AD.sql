USE [IsoMetrix_QA]
GO
/****** Object:  StoredProcedure [iso_bespoke].[SP_DataLoadIntoIsometrix_Employees]    Script Date: 11/17/2022 11:55:05 AM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*

Created By				: Paul Mamakoko

Date					: 2019/02/01
Funtion					: Import/Integration for Stakeholder Individual, Stakeholder Entity and Users	-	Developed for South Africa Energy Coal
Supporting Documents	: 
 
Deployment Site			: https://ch17.isometrix.net/IsoMetrix.Dev/default.aspx

EventName				: DailyJob_DataLoadIntoIsometrix_Employees
Execution				: Daily at 1AM
Replicator Module		: Stakeholder Individuals and Users


Modification History:
----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				Modified By				Change Code			Reason for modification
----------------------------------------------------------------------------------------------------------------------------------------------------------
2019-03-22				Mehrdad Abdollahi		-					Completing script for using in importing users and Stakeholder indivisual
2019-09-03				Mehrdad Abdollahi		-					Refactoring the script
2019-09-10				Mehrdad Abdollahi		-					Finalize the automated integration and adding logging and validating the differences
2020-02-03				Soretha Hill			-					Update username Alice to use user ID
2020-05-01				Mehrdad Abdollahi		-					Exclude the invalid records, send notification, add the exception report (in the stakeholder integration module management)
2020-10-08				Randall Toerien			-					Included Employee code to filter out invalid/duplicated records -- Replace ADLogon with Employee Code for Imports Users
2021-09-11				RevDEv					-					New user notification and pensioner deactivate rom usre/stakeholder and rejoin user
2021-11-12				Joachim J Prinsloo		0008				Refactored to remove direct insert into iso_core.t_user_security tables and usage of new iso_core.UserSecurityCreate
																	instead of the old iso_core.t_user_security proc.
2022-04-19				Wilhelm Oosthuizen		0009				Check if permissions exists before inserting it. 
2022-04-25				Wilhelm Oosthuizen		0010				I have removed the locking code that locked all new users as they are busy updating User and Stakeholder information. 
----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
*/
	
--exec iso_bespoke.SP_DataLoadIntoIsometrix_Employees @debug=0
ALTER   PROCEDURE [iso_bespoke].[SP_DataLoadIntoIsometrix_Employees]  (@debug As Bit =0)
AS

--DECLARE @debug As Bit =0

begin

Execute iso_bespoke.sp_BI_Event_Logger  @eventName = N'SP_DataLoadIntoIsometrix_Employees',@position = N'start'
	
declare @Integration_BatchID as uniqueidentifier
while exists (select top 1 BatchId from iso_bespoke.t_integration_saec where Name='Employees' and BatchStatus in( 'received','under processing') order by SystemCreateDateTime asc)
begin

begin try 
select top 1 @Integration_BatchID=BatchId from iso_bespoke.t_integration_saec where Name='Employees' and  BatchStatus in( 'received','under processing') order by SystemCreateDateTime asc
exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='under processing',@AdditionalInformation='processing has been started',@Name='Employees'
					
select @Integration_BatchID

		
-------------------------------------------------------------------------------------------------------------------------
--DROP ALL TEMP TABLES IF THEY EXIST
-------------------------------------------------------------------------------------------------------------------------



If Object_Id(N'tempdb..#t_updated_records')									Is Not Null	Drop Table #t_updated_records;
If Object_Id(N'tempdb..#validEmployeesToImport')							Is Not Null	Drop Table #validEmployeesToImport;
If Object_Id(N'tempdb..#validUsersToImport')								Is Not Null	Drop Table #validUsersToImport;
If Object_Id(N'tempdb..#NewValidEmployeesToImport')							Is Not Null	Drop Table #NewValidEmployeesToImport;
If Object_Id(N'tempdb..#accountLockUserInfo')								Is Not Null	Drop Table #accountLockUserInfo;
If Object_Id(N'tempdb..#UserList')											Is Not Null	Drop Table #UserList;
drop table if exists #user
drop table if exists #si
	
	
-------------------------------------------------------------------------------------------------------------------------
--DROP ALL TEMP TABLES IF THEY EXIST
-------------------------------------------------------------------------------------------------------------------------

-------------------------------------------------------------------------------------------------------------------------
--CREATE ALL TEMP TABLES
-------------------------------------------------------------------------------------------------------------------------	

Create Table #t_updated_records
(
id								Int Identity(1,1)
,recordid						UniqueIdentifier
,moduledefinitionid				UniqueIdentifier
,SAEC_source_value				Nvarchar(max)
,Isometrix_current_value		Nvarchar(max)
,RecordUpdated					Bit default(0)
,DefinitionUpdated				Bit default(0)
,rowid							int
);

-- RDA created newUserNotification ----
create table #NewValidEmployeesToImport
(
id int identity(1,1),
[User ID]								nvarchar(max) 	collate Latin1_General_CI_AS,
[Email address]						nvarchar(max) 	collate Latin1_General_CI_AS
);

-- RDA created lockUser ----
create table #accountLockUserInfo
(
id							    int				identity(1,1),
userid							nvarchar(max) 	collate Latin1_General_CI_AS,
email							nvarchar(max) 	collate Latin1_General_CI_AS
);
----------------------

create table #validUsersToImport(
id int identity(1,1)
,[User ID]								nvarchar(max) 	collate Latin1_General_CI_AS
,[Email address]						nvarchar(max) 	collate Latin1_General_CI_AS
,[Employee Code]						nvarchar(max) 	collate Latin1_General_CI_AS
,[DTI_MAN_LEVEL - DTI Management Level]	nvarchar(max) 	collate Latin1_General_CI_AS
,UserGroup								nvarchar(max) 	collate Latin1_General_CI_AS
,UserGroupId							nvarchar(max) 	collate Latin1_General_CI_AS
,[Primary Position]						nvarchar(max) 	collate Latin1_General_CI_AS
,[First name]							nvarchar(max) 	collate Latin1_General_CI_AS
,[Last name]							nvarchar(max) 	collate Latin1_General_CI_AS
,[Employee Status]						nvarchar(max) 	collate Latin1_General_CI_AS
,NatureOfContract						nvarchar(max) 	collate Latin1_General_CI_AS
,ReportsToEmployeeCode					nvarchar(max) 	collate Latin1_General_CI_AS
,IsProcessed							bit default(0)
,IsFailedInUser							bit default(0)
,IsFailedInLineManager					bit default(0)
);
 
-------------------------------------------------------------------------------------------------------------------------
--CREATE ALL TEMP TABLES
-------------------------------------------------------------------------------------------------------------------------

/***********************************************************************************************************************/
------------------------------------DECLARATION OF VARIABLES--------------------------------------------------							
/***********************************************************************************************************************/
Declare  
@sessionuserid												Uniqueidentifier
,@sessionid													Uniqueidentifier
,@languageid												UniqueIdentifier
,@xml														Xml
,@bit_bi_debug												Bit	= @debug
,@txt_eventName												nvarchar(max)
,@addInfoText												nvarchar(max)

,@tvp_item													iso_trans.tt_spe_module_data_item
,@tvp_item_data												iso_trans.tt_spe_module_data_item_data
/*--------------------------------------------- acronyms ---------------------------------------------*/
--si	--Stakeholder Individual
--xxx	XXXXXXX

/*------------------------------------------- module info --------------------------------------------*/

,@si_moduleid												UniqueIdentifier	=	N'DBB8904E-6939-4E34-841E-659DB6C1A25E'	--Stakeholder Individual	
,@si_instanceid												UniqueIdentifier	=	N'E686D312-3E2F-4E66-9EAD-AC71C09267DD'	--Stakeholder Individual
		
/*------------------------------------------- module info --------------------------------------------*/		
	
/*-------------------------------------- module definition info --------------------------------------*/
	
/*------------------------------------------- Start Stakeholder Individual --------------------------------------------*/		
,@moddef_si_hiddenbiimportintegrationrecord					UniqueIdentifier	=	'17DBC7C7-76DA-4C79-80EF-6A198CF3E452'	--Hidden_BI_ImportIntegrationRecord		Ctrl Type: (dropdown)	Src: A4DA691B-B7B2-406A-A535-7D4F9B92A5B9	user_defined_source		Yes / No (1/0)
,@moddef_si_accesscontactinformation						UniqueIdentifier	=	'72B1FE8B-186F-4363-84AE-B844D349555E'	--Access contact information		Ctrl Type: (checkbox)
,@moddef_si_age												UniqueIdentifier	=	'1BC13F9E-47D7-436E-A5BB-97E88B8D86F5'	--Age		Ctrl Type: (formula)
,@moddef_si_applicablebusinessunits							UniqueIdentifier	=	'4CFB2165-708B-4D55-9988-9CDCB5487291'	--Applicable business units		Ctrl Type: (checkbox list - multiselect)	Src: CCBF511A-4701-4AE2-8C41-17AC3CC1900E	system_source		LevelList
,@moddef_si_applicableimpacttypes							UniqueIdentifier	=	'65F1B5F4-17B9-48FE-817D-B27F54AB360E'	--Applicable impact types		Ctrl Type: (checkbox list - multiselect)	Src: F2944F64-A231-4273-9388-CB22351B6396	system_source		ViewList
,@moddef_si_comments1										UniqueIdentifier	=	'9EAB7FD6-BA53-4DAC-8CC9-435444A0C6C4'	--Comments 1		Ctrl Type: (textbox_nvarchar)
,@moddef_si_comments2										UniqueIdentifier	=	'B1285D5A-AE37-4DC8-92F6-4FD64E3807A4'	--Comments 2		Ctrl Type: (textbox_nvarchar)
,@moddef_si_communitytrigger								UniqueIdentifier	=	'3AB645CE-2364-48F8-9C10-499657485AB9'	--Community Trigger		Ctrl Type: (dropdown)	Src: A4DA691B-B7B2-406A-A535-7D4F9B92A5B9	user_defined_source		Yes / No (1/0)
,@moddef_si_correspondanceaddress							UniqueIdentifier	=	'3CCEEABE-61CA-41A4-A905-05C200CE97BA'	--Correspondance address		Ctrl Type: (textbox_nvarchar)
,@moddef_si_currentjobprofile								UniqueIdentifier	=	'E9A39B73-DFAF-4168-B5EB-1E0C9F017650'	--Current job profile		Ctrl Type: (dropdown)	Src: F6361060-8F55-405A-846D-AA4DC4634F05	module_source		Core - Job Profile
,@moddef_si_currentoccupation								UniqueIdentifier	=	'33E1B2F3-56CA-439E-9185-81F5E9A306CA'	--Current occupation		Ctrl Type: (textbox_nvarchar)
,@moddef_si_currentoccupationformula						UniqueIdentifier	=	'4C0B839D-7FFF-455E-B7F6-32FA9BD445E3'	--Current occupation Formula		Ctrl Type: (formula)
,@moddef_si_dateofbirth										UniqueIdentifier	=	'501DB50D-5488-43AF-91D3-B74D77CC09A3'	--Date of birth		Ctrl Type: (calendar)
,@moddef_si_designation										UniqueIdentifier	=	'DE0171C4-DDEA-47BD-A5D5-F4DF639EC9E2'	--Designation		Ctrl Type: (textbox_nvarchar)
,@moddef_si_emailaddress									UniqueIdentifier	=	'D6050013-0413-45E9-87EB-942CD2CF9BA7'	--Email address		Ctrl Type: (textbox_nvarchar)
,@moddef_si_employeecontractortrigger						UniqueIdentifier	=	'CC58656B-8F8E-4663-9184-157DAA80B0D6'	--Employee Contractor Trigger		Ctrl Type: (dropdown)	Src: A4DA691B-B7B2-406A-A535-7D4F9B92A5B9	user_defined_source		Yes / No (1/0)
,@moddef_si_firstname										UniqueIdentifier	=	'E186B9E5-4102-409D-8F57-7355938C09D9'	--First name		Ctrl Type: (textbox_nvarchar)
,@moddef_si_fullname										UniqueIdentifier	=	'16CE7364-9A28-43D8-9EE9-D2609B77196D'	--Full name		Ctrl Type: (textbox_nvarchar)
,@moddef_si_fullnameandidconcatenationformula0				UniqueIdentifier	=	'FF6FAC21-234E-45AF-8A83-464E3AF55141'	--Fullname and ID Concatenation Formula0		Ctrl Type: (formula)
,@moddef_si_gender											UniqueIdentifier	=	'BC0B3729-5DA7-493E-BA90-653F5C3E6151'	--Gender		Ctrl Type: (dropdown)	Src: 1E104589-8C0E-438D-A262-E0232782EB23	user_defined_source		Gender
,@moddef_si_highestlevelofeducation							UniqueIdentifier	=	'305523F4-2581-484F-B20F-983A40ACDE60'	--Highest level of education		Ctrl Type: (dropdown)	Src: 8022D80A-2D3A-47E0-8570-D9BE32C81804	user_defined_source		EHS - Highest level of education
,@moddef_si_identificationnumber							UniqueIdentifier	=	'5A680F16-7C29-49C2-9698-68C906C1F35F'	--Identification number		Ctrl Type: (textbox_nvarchar)
,@moddef_si_isthecorrespondenceaddressdifferenttothestreetaddress	UniqueIdentifier	=	'DB350B2C-C01A-40C0-BD35-5BD957C9AE4D'	--Is the correspondence address different to the street address?		Ctrl Type: (checkbox)
,@moddef_si_joblevel										UniqueIdentifier	=	'477248B5-80D9-486C-A06B-B029A1BAC01C'	--Job level 		Ctrl Type: (textbox_nvarchar)
,@moddef_si_knownas											UniqueIdentifier	=	'BED0557B-BBC2-46C1-B571-BE60A267F0EA'	--Known as		Ctrl Type: (textbox_nvarchar)
,@moddef_si_lastname										UniqueIdentifier	=	'A9D1A3E8-C561-452A-A1F4-7BCB496B365F'	--Last name		Ctrl Type: (textbox_nvarchar)
,@moddef_si_linemanager										UniqueIdentifier	=	'3F684473-0376-404D-A7B5-12AECF29AE9D'	--Line manager		Ctrl Type: (dropdown)	Src: 7BFF7361-A659-4C00-999F-63B5ADD09F01	system_source		UserList
,@moddef_si_linkedseg										UniqueIdentifier	=	'4367DEF8-6AD0-4E8F-8200-90741306AD14'	--Linked SEG		Ctrl Type: (dropdown)	Src: EFE06A82-9B33-4742-8C24-B86E8BF5B279	module_source		OHM - SEG & Stressors
,@moddef_si_map												UniqueIdentifier	=	'6A7B2112-2526-41F1-893D-2702E81144D7'	--Map		Ctrl Type: (map)
,@moddef_si_matrix											UniqueIdentifier	=	'5CEF7518-2F82-4BE7-90A0-E2457F771946'	--Matrix		Ctrl Type: (image_upload)
,@moddef_si_nationality										UniqueIdentifier	=	'447AC363-4DFF-4821-AB92-6695191EC822'	--Nationality		Ctrl Type: (dropdown)	Src: A5C5C027-DEC9-4B56-90E4-F345B673A02A	user_defined_source		Nationality
,@moddef_si_nextjobprofile									UniqueIdentifier	=	'83B450D0-E360-4554-B114-13B758D7D906'	--Next job profile		Ctrl Type: (dropdown)	Src: F6361060-8F55-405A-846D-AA4DC4634F05	module_source		Core - Job Profile
,@moddef_si_notuseddesignation								UniqueIdentifier	=	'AC925CE8-4D7E-4028-8A5D-849233FB548F'	--NotUsed - Designation		Ctrl Type: (dropdown)	Src: 177FC5CD-ED59-4CB8-B369-D1E593506691	module_source		Job profile MDS
,@moddef_si_photo											UniqueIdentifier	=	'665D9884-49CE-4BCA-98E9-EBA2E6DF37EB'	--Photo		Ctrl Type: (image_upload)
,@moddef_si_primarycontactnumber							UniqueIdentifier	=	'E47C7BB6-4A97-41C7-9E5D-C3C6FDA1B25C'	--Primary contact number		Ctrl Type: (textbox_nvarchar)
,@moddef_si_secondarycontactnumber							UniqueIdentifier	=	'A7725878-35E5-4DA9-9D78-18F770172373'	--Secondary contact number		Ctrl Type: (textbox_nvarchar)
,@moddef_si_stakeholderassessment							UniqueIdentifier	=	'E6A3AF2C-1579-4E99-AD29-E078741F5FD6'	--Stakeholder assessment		Ctrl Type: (formula)
,@moddef_si_stakeholdercategories							UniqueIdentifier	=	'F1357856-7A84-4716-9B1D-077C87CC8591'	--Stakeholder categories		Ctrl Type: (checkbox list - multiselect)	Src: 6B04BE59-3676-4801-8C70-E0FD8E88D318	user_defined_source		Stakeholders Category
,@moddef_si_stakeholderinfluence							UniqueIdentifier	=	'1925A4AA-1738-4B62-AEBE-52B8F6C31096'	--Stakeholder influence		Ctrl Type: (dropdown)	Src: EE852E1E-215F-421B-BDAA-257925413CBE	user_defined_source		Social - Stakeholder Interest
,@moddef_si_stakeholderinterest								UniqueIdentifier	=	'31C7E767-EBB3-4298-91F8-6D2BB2087E27'	--Stakeholder interest		Ctrl Type: (dropdown)	Src: EE852E1E-215F-421B-BDAA-257925413CBE	user_defined_source		Social - Stakeholder Interest
,@moddef_si_stakeholdersupport								UniqueIdentifier	=	'60E6161A-A29E-4010-B97C-EF370B791A18'	--Stakeholder support		Ctrl Type: (dropdown)	Src: 125D0025-EE2B-48FA-AC0A-EAA41868934C	user_defined_source		Social - Stakeholder Support
,@moddef_si_startDate										UniqueIdentifier	=	'34BB3351-ED39-4465-808F-FCDA6D6FBA37'	--start date				Ctrl Type: (caledndar)	
,@moddef_si_status											UniqueIdentifier	=	'170F62D3-43C4-4548-A7C3-2E856B137AC8'	--Status		Ctrl Type: (dropdown)	Src: F51062FC-05B8-42E8-9B29-7CFD52D1E775	user_defined_source		Active / Inactive
,@moddef_si_streetaddress									UniqueIdentifier	=	'A02F0A7C-C785-431C-8D0C-921A485C8C97'	--Street address		Ctrl Type: (textbox_nvarchar)
,@moddef_si_tabtriggerformula								UniqueIdentifier	=	'1E97413E-20CE-49F7-815E-61B96DBCBADF'	--Tab trigger Formula		Ctrl Type: (formula)
,@moddef_si_title											UniqueIdentifier	=	'28C03054-D663-431B-9F65-38BE54617019'	--Title		Ctrl Type: (dropdown)	Src: E55D22FE-83D8-4D3F-AE31-439926D38694	user_defined_source		TitleList
,@moddef_si_uploadsupportingdocuments						UniqueIdentifier	=	'1F0A25D4-9905-4913-BC61-B1EED48CCCC6'	--Upload Supporting Documents		Ctrl Type: (link)
,@moddef_si_username										UniqueIdentifier	=	'E05F38EE-75CD-40A0-BEF7-05E785266569'	--Username		Ctrl Type: (textbox_nvarchar)
,@moddef_si_Z_Username										UniqueIdentifier	=	'5533141F-348A-4F68-B1A5-25BC40D59671'	--Z_Username	Ctrl Type: (textbox_nvarchar)
,@moddef_si_vulnerabilityconfirmed							UniqueIdentifier	=	'AEDC9FCF-6D3C-441F-AF04-32727FF4FB69'	--Vulnerability confirmed		Ctrl Type: (dropdown)	Src: A4DA691B-B7B2-406A-A535-7D4F9B92A5B9	user_defined_source		Yes / No (1/0)
,@moddef_si_vulnerabilitydescription						UniqueIdentifier	=	'FA88FC96-2078-4A7D-B988-CBDCC1AAE0BC'	--Vulnerability description		Ctrl Type: (textbox_nvarchar)
,@moddef_si_vulnerabilitytype								UniqueIdentifier	=	'2A441998-4C0E-41D7-99CD-F523407F28F0'	--Vulnerability type		Ctrl Type: (checkbox list - multiselect)	Src: 8399AC6B-30EB-4AD4-BC07-87085ECE197A	user_defined_source		Social - Vulnerability Type
/*------------------------------------------- End Stakeholder Individual --------------------------------------------*/

/*-------------------------------------- module definition info --------------------------------------*/

		
/*-------------------------------------- declaration of any user defined source items --------------------------------------*/

/*--(SourceId - 1E104589-8C0E-438D-A262-E0232782EB23 (Gender)----------------------------------------------------------------*/
,@src_si_Gender_Female										UniqueIdentifier	=	N'C73E32A3-A24F-4AA8-83B4-FD6A8AF84E54'
,@src_si_Gender_Male										UniqueIdentifier	=	N'D2AF7F03-7D4E-410D-BB45-F84F37234F81'
/*---------------------------------------------------------------------------------------------------------------------------*/
		
/*--SourceId - A4DA691B-B7B2-406A-A535-7D4F9B92A5B9 (Yes / No (1/0))----------------------*/
,@src_yesno10_no											UniqueIdentifier	=	'E4DB7081-5761-4AE9-B28E-2F709771E997'	--No
,@src_yesno10_yes											UniqueIdentifier	=	'14F2FBA0-4B57-42AA-9CBA-F1D9C372D3E6'	--Yes
/*-----------------------------------------------------------------------------------------------------------------*/
 		
,@sourceid_activeinactive									UniqueIdentifier	=	'F51062FC-05B8-42E8-9B29-7CFD52D1E775'	--Active / Inactive	
/*--SourceId - F51062FC-05B8-42E8-9B29-7CFD52D1E775 (Active / Inactive)----------------------*/
,@src_activeinactive_active									UniqueIdentifier	=	'5868055A-5368-4F65-B9DF-C6220408FB8C'	--Active
,@src_activeinactive_inactive								UniqueIdentifier	=	'396A9071-2420-4F72-A986-171091D0C3BA'	--Inactive
/*-----------------------------------------------------------------------------------------------------------------*/

,@sourceid_industry											UniqueIdentifier	=	'5FFAA160-F7C8-48CF-92A7-693A4315C723'	--Industry	
/*--SourceId - 5FFAA160-F7C8-48CF-92A7-693A4315C723 (Industry)----------------------*/
,@src_industry_oilandgas									UniqueIdentifier	=	'B3390A94-9CE8-47FA-B325-FD9E77948F68'	--Oil and Gas
,@src_industry_manufacturing								UniqueIdentifier	=	'5AB21303-2C23-4630-9D76-F6D5E3A7FBE8'	--Manufacturing
,@src_industry_mining										UniqueIdentifier	=	'7A795AF6-AA4C-4822-8A12-9F50F947D206'	--Mining
/*-----------------------------------------------------------------------------------------------------------------*/

,@sourceid_stakeholderscategory								UniqueIdentifier	=	'6B04BE59-3676-4801-8C70-E0FD8E88D318'	--Stakeholders Category	
/*--SourceId - 6B04BE59-3676-4801-8C70-E0FD8E88D318 (Stakeholders Category)----------------------*/
,@src_stakeholderscategory_employee							UniqueIdentifier	=	'80CBC94B-D27A-4781-8546-07EB211B5340'	--Employee
,@src_stakeholderscategory_community						UniqueIdentifier	=	'E9E07DEE-88B2-47BB-BFE5-4D1B7AE6B637'	--Community
,@src_stakeholderscategory_contractor						UniqueIdentifier	=	'14E20951-A8FA-457F-840D-69AF3ADF1A58'	--Contractor
,@src_stakeholderscategory_media							UniqueIdentifier	=	'CE3F06AE-C0F8-4FDD-976E-24EDF62C2A27'	--Media
,@src_stakeholderscategory_nongovernmentalorganisation		UniqueIdentifier	=	'DB6F4EC6-2FA8-42FA-B766-C68580153442'	--Non-Governmental Organisation
,@src_stakeholderscategory_regulatoryauthority				UniqueIdentifier	=	'1903FBC3-4197-4C93-A6BB-202D6F1F3D18'	--Regulatory Authority
,@src_stakeholderscategory_suppliervendor					UniqueIdentifier	=	'A21BD8C6-F34E-43AB-A771-3B337092F3EC'	--Supplier / Vendor
,@src_stakeholderscategory_customer							UniqueIdentifier	=	'078B2695-4A91-4384-BD6C-A20B6DB0083F'	--Customer
,@src_stakeholderscategory_governancegroup					UniqueIdentifier	=	'1B0989DB-F57A-482A-8BD3-4ACDAE293AF9'	--Governance Group
,@src_stakeholderscategory_government						UniqueIdentifier	=	'43D55E23-7DB7-4107-AB46-40CCC8850529'	--Government
,@src_stakeholderscategory_investor							UniqueIdentifier	=	'07A45FF2-EE1A-4DAF-9BEC-30B5AEF71A97'	--Investor
/*-----------------------------------------------------------------------------------------------------------------*/

/*--(processflowid Stakeholder Individual)-------------------------------------------------*/
,@processflowid_si_add_phase								UniqueIdentifier	=	N'8E523455-3C64-4A5F-BD07-5FDFC659DF9F'
,@processflowid_si_edit_phase								UniqueIdentifier	=	N'E6C05946-07DA-4E4C-8647-B0A4103AE1EB'
/*---------------------------------------------------------------------------------------------------------------------------*/

/*---------------------------------------------------------------------------------------------------------------------------*/

,@sourceid_levellist										UniqueIdentifier	=	'CCBF511A-4701-4AE2-8C41-17AC3CC1900E'	--LevelList
,@sourceid_viewlist											UniqueIdentifier	=	'F2944F64-A231-4273-9388-CB22351B6396'	--ViewList
,@state_visible_id_active                                   Uniqueidentifier    =	N'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
,@state_visible_id_inactive                                  Uniqueidentifier    =	N'69F5C323-0A31-4EAE-AEB2-2E6B4F935CDD'
,@SAEC														Uniqueidentifier	=	'4CEE9A75-7667-44E9-A0C1-77AD5092E86C'
		
/*---------------------------------------------------------------------------------------------------------------------------*/
,@accountLock_adminLocked									Uniqueidentifier	=	'3028C472-EF64-46DC-AECF-D34B0F99A31B' --admin lock
,@user_template_surName										Uniqueidentifier	=	'A834E5ED-A31D-4D48-888C-DBB75830CDE6' --Surname
,@user_template_firstName									Uniqueidentifier	=	'38AB8B84-24FF-47F4-BB63-F7C20F413AD6' --First name
,@user_template_LineManager									Uniqueidentifier	=	'38288667-36E3-40E4-AED0-B9B6F54A7C72' --Line manager
,@user_template_JobProfile									Uniqueidentifier	=	'80805C06-49DE-4509-9A15-1FE0B1B86F79' --Job profile
,@user_template_Title										Uniqueidentifier	=	'A517E7C1-EB8E-42A4-BFA3-CFA8C623FA4A' --Title
,@user_template_alternativemail								Uniqueidentifier	=	'1FEBF06B-04B3-4FA8-99DD-C0D2E2B791F0' --laetrnative email
,@user_template_mobilenumber								Uniqueidentifier	=	'295FD3BE-3838-4D9E-88D2-EF2AD9FEA576' --mobile number
,@user_template_homenumber									Uniqueidentifier	=	'1A1DF463-589A-4304-8B49-D529B7C6647B' --home number
,@user_template_homeaddress									Uniqueidentifier	=	'866FE52C-FFDD-4BFA-8E78-0673EBEB3FF6' --homeaddress
,@user_template_workaddress									Uniqueidentifier	=	'084545B5-7E07-4594-9596-B3E369048A5D' --workaddress
,@user_template_designation									Uniqueidentifier	=	'32EC01E1-2FE2-4494-BC7B-1B5797AC3CF6' --designation
,@user_template_department									Uniqueidentifier	=	'b63012ab-c12f-48f4-a7b7-b0a0083bd62d' --udf_department
,@user_default_interface									Uniqueidentifier	=	'8DFC3A3E-72C6-4557-BF68-8EBEF25E4AD2' --HSE - Advanced

,@employee_job_level_JNR_MAN_Junior_Management				nvarchar(255)		=	N'Junior Management'
,@employee_job_level_MID_MAN_Middle_Management				nvarchar(255)		=	N'Middle Management'
,@employee_job_level_SNR_MAN_Senior_Management				nvarchar(255)		=	N'Senior Management'
,@employee_job_level_TOP_MAN_Top_Management					nvarchar(255)		=	N'Top Management'

,@user_group_basic_user_id									Uniqueidentifier	=	'FB99D5C5-07E2-4631-811C-2AC24CAC4164' --Basic User
,@user_group_general_user_id								Uniqueidentifier	=	'45D6265A-3F3A-4D9F-A9D1-E9747B5D132C' --General User
--,@user_group_advanced_user_id								Uniqueidentifier	=	'731F6A98-CEB3-4CB7-B32E-7B9ECD838E24' --Advanced User
,@user_group_basic_user										nvarchar(255)		=	N'Basic User'
,@user_group_general_user									nvarchar(255)		=	N'General User'
--,@user_group_advanced_user									nvarchar(255)		=	N'Advanced User'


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
		
,@int_batchid													int
,@tvp_sourceid													iso_core.tt_sourceid_import  
,@id															int	 --only for while counter
/*----------------------------------------- adhoc variables  -----------------------------------------*/

/***********************************************************************************************************************/
------------------------------------DECLARATION OF VARIABLES---------------------------------------------------							
/***********************************************************************************************************************/


/***********************************************************************************************************************/
----------------------------------- Own Select Statements / Logic--------------------------------------------------------
/***********************************************************************************************************************/
-------Get Session and user id

select Top 1 
 @sessionid		=	s.id
,@sessionuserid	=	l.userid
from 
iso_core.t_user u
Join iso_core.t_login	l on l.userid = u.id
Join iso_core.t_session s On s.loginid	=	l.id
Where 
--u.username = 'alice'  /*SHill 20200203 update to ID*/
u.id = 'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'
order by
l.sq desc 


-- This will set the languageid to the default language for the user, otherwise English
Select   
@languageid		=	IsNull
(
								
(     
Select  l.languageid From iso_core.fn_inline_language(@sessionuserid) l 
)
,
(
Select top 1 id from iso_core.t_language where [name] = 'English'
)
);


/***********************************************************************************************************************/
-------------------------------------------Import for Users--------------------------------------------------------------
/***********************************************************************************************************************/
	
--/*	/*Modified 2020-05-01 - Mehrdad - Exclude the invalid records */
--/*	/*Modified 2020-05-01 - Randall - Exclude the invalid records using Employee code*/
update iso_bespoke.t_integration_saec_employees
set IsFailedForUser=null, IsFailedForStakeholder=null,FailureReasonForUser=null,FailureReasonForStackeholderIndividual=null
where BatchId=@Integration_BatchID

 
SELECT 
 a.[Id]
--,a.[ADUserLogon]
,a.[EmployeeCode]
,a.DateEngaged
into #user
FROM [iso_bespoke].VW_integration_saec_employees a
inner join 
		(select
			EmployeeCode,
			max(DateEngaged ) DateEngaged
		 from iso_bespoke.VW_integration_saec_employees b
			where 
			b.BatchId=@Integration_BatchID and b.EmployeeCode is not null and b.EmployeeCode!=''
		 group by 
			b.BatchId,
			b.EmployeeCode
		) c on a.EmployeeCode=c.EmployeeCode and a.DateEngaged=c.DateEngaged
where a.BatchId=@Integration_BatchID
and a.EmployeeCode	is not null and a.EmployeeCode!=''


					
update a set a.IsFailedForUser=1, a.FailureReasonForUser='Duplicate: Older Record'
	from iso_bespoke.t_integration_saec_employees a
	inner join #user u on a.EmployeeCode=u.EmployeeCode and a.DateEngaged<u.DateEngaged
where a.BatchId=@Integration_BatchID


update e set  IsFailedForUser=1, FailureReasonForUser='Terminated person was never User'
	from iso_bespoke.t_integration_saec_employees e
	left join iso_core.t_user u on e.ADUserLogon=u.username
where BatchId=@Integration_BatchID 
and e.EmployeeStatus='Terminated' 
and (ADUserLogon!='' and ADUserLogon is not null) 
and isnull(e.IsFailedForUser,0)=0 
and u.id is null;

-- select * from 
--  iso_bespoke.t_integration_saec_employees e
--	left join iso_core.t_user u on e.ADUserLogon=u.username
--	where 
--	--BatchId=@Integration_BatchID 
----and
--e.EmployeeStatus='Terminated' 
--and (ADUserLogon!='' and ADUserLogon is not null) 
--and isnull(e.IsFailedForUser,0)=0 
--and u.id is null;
					
update a set a.IsFailedForUser=1, a.FailureReasonForUser='Missing Required User Data'
	from iso_bespoke.t_integration_saec_employees a
left outer join iso_core.t_user_definition_translation udt on udt.value_nvarchar=a.EmployeeCode and  udt.languageid='A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
left outer join iso_core.t_user_definition ud on ud.id=udt.userdefinitionid and ud.usertemplateid='b63012ab-c12f-48f4-a7b7-b0a0083bd62d'

where a.BatchId=@Integration_BatchID 
and  udt.value_nvarchar is null
and isnull(a.IsFailedForUser,0)=0
and a.EmployeeStatus!='Terminated'
and
( a.ADUserLogon				is null or a.ADUserLogon=''
or a.EmailAddress				is null or a.EmailAddress=''
--or a.ReportsToEmployeeCode		is null or a.ReportsToEmployeeCode=''
or a.FirstName					is null or a.FirstName='' 
or a.LastName					is null or a.LastName='' 
or a.EmployeeCode				is null or a.EmployeeCode='' 
or a.EmployeeStatus				is null or a.EmployeeStatus='' 
or a.JobTitleShortDesc			is null or a.JobTitleShortDesc='' 
or a.DateOfBirth				is null or a.DateOfBirth='' 
or a.GenderDesciption			is null or a.GenderDesciption='' 	
)

update a set a.IsFailedForUser=1,a.FailureReasonForUser='Missing Required User Data'
	from iso_bespoke.t_integration_saec_employees a
where a.BatchId=@Integration_BatchID 
and isnull(a.IsFailedForUser,0)=0
and (a.EmployeeCode		is null or a.EmployeeCode='')
					
update iso_bespoke.t_integration_saec_employees set IsFailedForUser=1,FailureReasonForUser='Invalid duiplicate'
where batchid=@Integration_BatchID and EmployeeCode in 
(select EmployeeCode from #user group by EmployeeCode having count(*)>1)
					

					
		

--SI
SELECT
 a.[Id]
,a.[EmployeeCode]
,a.DateEngaged
into #si
FROM [iso_bespoke].VW_integration_saec_employees a
inner join (
		select EmployeeCode,max(DateEngaged ) DateEngaged 
		from iso_bespoke.VW_integration_saec_employees b
		where BatchId=@Integration_BatchID
		and b.EmployeeCode				is not null and b.EmployeeCode!='' 
		--and	b.FirstName					is not null and b.FirstName!='' 
		--and b.LastName					is not null and b.LastName!='' 
		--and b.EmployeeStatus				is not null and b.EmployeeStatus!='' 
		--and b.JobTitleShortDesc			is not null and b.JobTitleShortDesc!='' 
		--and b.DateOfBirth					is not null and b.DateOfBirth!='' 
		--and b.GenderDesciption			is not null and b.GenderDesciption!='' 
		group by b.EmployeeCode
		) c on a.EmployeeCode=c.EmployeeCode and a.DateEngaged=c.DateEngaged
where 
a.BatchId=@Integration_BatchID
and a.EmployeeCode is not null and a.EmployeeCode!=''
--and	a.FirstName					is not null and a.FirstName!='' 
--and a.LastName					is not null and a.LastName!='' 
--and a.EmployeeStatus			is not null and a.EmployeeStatus!='' 
--and a.JobTitleShortDesc			is not null and a.JobTitleShortDesc!='' 
--and a.DateOfBirth				is not null and a.DateOfBirth!='' 
--and a.GenderDesciption			is not null and a.GenderDesciption!='' 


update a set a.IsFailedForStakeholder=1 ,a.FailureReasonForStackeholderIndividual='Duplicate: Older Record'
from iso_bespoke.t_integration_saec_employees a
inner join #si u on a.EmployeeCode=u.EmployeeCode and a.DateEngaged<u.DateEngaged
where a.BatchId=@Integration_BatchID  

				
update a set a.IsFailedForStakeholder=1,a.FailureReasonForStackeholderIndividual='Missing required fields'
from iso_bespoke.t_integration_saec_employees a
where 
a.BatchId=@Integration_BatchID 
and isnull(a.IsFailedForStakeholder,0)=0
and (a.EmployeeCode		is null or a.EmployeeCode='')


update a set a.IsFailedForStakeholder=1,a.FailureReasonForStackeholderIndividual='Missing required fields'
from iso_bespoke.t_integration_saec_employees a
left outer join iso_core.t_user_definition_translation udt on udt.value_nvarchar=a.EmployeeCode and  udt.languageid='A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
left outer join iso_core.t_user_definition ud on ud.id=udt.userdefinitionid and ud.usertemplateid='b63012ab-c12f-48f4-a7b7-b0a0083bd62d'
where
a.BatchId=@Integration_BatchID 
and  udt.value_nvarchar is null
and isnull(a.IsFailedForStakeholder,0)=0
and a.EmployeeStatus!='Terminated'
and
(  a.FirstName					is null or a.FirstName='' 
or a.LastName					is null or a.LastName='' 
or a.EmployeeCode				is null or a.EmployeeCode='' 
or a.EmployeeStatus				is null or a.EmployeeStatus='' 
or a.JobTitleShortDesc			is null or a.JobTitleShortDesc='' 
or a.DateOfBirth				is null or a.DateOfBirth='' 
or a.GenderDesciption			is null or a.GenderDesciption='' 	
)

/*
update e set  e.IsFailedForStakeholder=1 ,FailureReasonForStackeholderIndividual='Terminated person was never Stakeholder Individual'
from iso_bespoke.t_integration_saec_employees e
left join iso_trans.t_module_data  d on d.moduledefinitionid=@moddef_si_identificationnumber and e.EmployeeCode=d.value_nvarchar
where BatchId=@Integration_BatchID 
and e.EmployeeStatus='Terminated' 
and isnull(e.IsFailedForStakeholder,0)=0
--and e.FailureReasonForStackeholderIndividual= 'Missing required fields' 
and d.id is null*/
					
update iso_bespoke.t_integration_saec_employees set IsFailedForStakeholder=1,FailureReasonForStackeholderIndividual='Invalid duiplicate'
where 
batchid=@Integration_BatchID
and EmployeeCode in (
				select 
				EmployeeCode
				from #si
				group by EmployeeCode
				having count(*)>1)


				
				
/*Modified 2020-05-01 - Mehrdad - Exclude the invalid records */
/*Modified 2020-05-01 - Randall - Exclude the invalid records based employee code*/

select 
row_number() over (order by si.id) as id
,[First name]
,[Last name]
,[Employee Code]
,[Employee Status]
,[DTI_MAN_LEVEL - DTI Management Level]
,[Primary Position]
,[Date Engaged]
,[Birth Date]
,Gender
,[User ID]
,[Email address]
-- 6/29/2021 Modified - RDA - apply basic user permissions to all new users
--,(case 
--	when [DTI_MAN_LEVEL - DTI Management Level] in (@employee_job_level_JNR_MAN_Junior_Management,@employee_job_level_MID_MAN_Middle_Management,@employee_job_level_SNR_MAN_Senior_Management,@employee_job_level_TOP_MAN_Top_Management) then @user_group_general_user_id
--	else @user_group_basic_user_id
--end) UserGroupId
--,(case 
--	when [DTI_MAN_LEVEL - DTI Management Level] in (@employee_job_level_JNR_MAN_Junior_Management,@employee_job_level_MID_MAN_Middle_Management,@employee_job_level_SNR_MAN_Senior_Management,@employee_job_level_TOP_MAN_Top_Management) then @user_group_general_user
--	else @user_group_basic_user
--end) UserGroup
,@user_group_basic_user_id as UserGroupId
,@user_group_basic_user as UserGroup
,si.NatureOfContract
,c.id as recordId
,c.recordnumber
,c.dv	
,u.id as ExistingUserId
,ReportsToEmployeeCode
,1 as InsertUpdateUser
,IsFailedForUser
,IsFailedForStakeholder
into #validEmployeesToImport
from 
(SELECT 
ROW_NUMBER() over (order by allEmployee.EmployeeCode)	as id
,allEmployee.FirstName									as [First name]								
,allEmployee.LastName									as [Last name]				
,allEmployee.EmployeeCode								as [Employee Code]				
,allEmployee.EmployeeStatus								as [Employee Status]			
,allEmployee.Dti_Man_Level_Name							as [DTI_MAN_LEVEL - DTI Management Level]	 
,allEmployee.JobTitleShortDesc							as [Primary Position]	
,allEmployee.DateEngaged								as [Date Engaged]											
,allEmployee.DateOfBirth								as [Birth Date]				
,allEmployee.GenderDesciption							as [Gender]			
,allEmployee.ADUserLogon								as [User ID]							
,allEmployee.EmailAddress								as [Email address]						
,manager.ADUserLogon									as [Reports to user id]					
,allEmployee.NatureOfContract							as NatureOfContract														
,allEmployee.ReportsToEmployeeCode						as ReportsToEmployeeCode
,isnull(allEmployee.IsFailedForUser,0)					as IsFailedForUser
,isnull(allEmployee.IsFailedForStakeholder,0)			as IsFailedForStakeholder							
FROM 
--iso_bespoke.VW_integration_saec_employees as allEmployee
--left outer join iso_bespoke.VW_integration_saec_employees as manager on allEmployee.ReportsToEmployeeCode=manager.EmployeeCode and manager.BatchId=@Integration_BatchID

[iso_bespoke].[t_integration_saec_employees] as allEmployee
left outer join [iso_bespoke].[t_integration_saec_employees]  as manager on allEmployee.ReportsToEmployeeCode=manager.EmployeeCode and manager.BatchId=@Integration_BatchID
/*Modified 2020-05-01 - Mehrdad - Exclude the invalid records */
and (isnull(manager.IsFailedForUser,0) =0 or isnull(manager.IsFailedForStakeholder,0)=0)
--left outer join iso_trans.t_module_data as existingManager On existingManager.value_nvarchar = allEmployee.EmployeeCode And existingManager.moduledefinitionid = @moddef_si_identificationnumber
where allEmployee.BatchId=@Integration_BatchID
/*Modified 2020-05-01 - Mehrdad - Exclude the invalid records */
and (isnull(allEmployee.IsFailedForUser,0) =0 or isnull(allEmployee.IsFailedForStakeholder,0)=0)
--and allEmployee.EmployeeCode in ('20021457')
) as si
Left Join iso_trans.t_module_data b On b.value_nvarchar = si.[Employee Code] And b.moduledefinitionid = @moddef_si_identificationnumber
Left Join iso_trans.t_module c on c.id = b.recordid and c.moduleid = @si_moduleid and c.instanceid = @si_instanceid
--left join iso_core.t_user u on si.[Email address]=u.email
/*CH05 added employee code modify */
--left join iso_core.t_user_definition_translation udt on udt.value_nvarchar = si.[Employee Code]

left join (
select 
u.id,
udt.value_nvarchar
from 
 iso_core.t_user u 
left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_department
left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid 
) u on u.value_nvarchar = si.[Employee Code]

--Oyun added 2021.09.12
update  u1
set ExistingUserId=u2.id
from #validEmployeesToImport u1
join iso_core.t_user u2 on u1.[Email address]=u2.email
where u1.ExistingUserId is null

--where u.id is not null 
--or si.[Primary Position]!=lower('Pensioner')

--and allEmployee.EmployeeCode in ('20021457')

--select * from  #validEmployeesToImport
--return


begin 

select count(*) as CountOfNewStakeholderIndividuals from #validEmployeesToImport where IsFailedForStakeholder!=1 and recordId is null
			
select count(*)  as CountOfNewUsers
from #validEmployeesToImport  si
where ExistingUserId is null
and	(si.[User ID] is not null and si.[User ID] != '')
and (si.[Email address] is not null and si.[Email address] !='')
and	((si.ReportsToEmployeeCode is not null and si.ReportsToEmployeeCode!=''))
and IsFailedForUser!=1
and [User ID]is not null

end;
			
--exec iso_bespoke.SP_DataLoadIntoIsometrix_Employees @debug=1
--select * from #validEmployeesToImport
--return
--inserting users and updating existing users excluding "Line manager"
set @addInfoText ='processing for users has been started, there are '
+convert(nvarchar(max),(select count(distinct [User ID]) from #validEmployeesToImport where isnull(IsFailedForUser,0)=0)) +' valid users to be processed,'
+convert(nvarchar(max),(select count(distinct [User ID]) from #validEmployeesToImport inner join iso_core.t_user on [User ID]=username where isnull(IsFailedForUser,0)=0)) +' existing user,'
+convert(nvarchar(max),(select count(distinct [User ID]) from #validEmployeesToImport left join iso_core.t_user on [User ID]=username where isnull(IsFailedForUser,0)=0 and username is null) ) +' new user'
exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='under processing',@AdditionalInformation=@addInfoText,@Name='Employees'


				
update #validEmployeesToImport
set InsertUpdateUser=0
where (ExistingUserId in (
select ExistingUserId
from(
select
e.ExistingUserId
,max(case 
when 
u.email<>e.[Email address] 
or (ud.usertemplateid=@user_template_firstName and ud.value_nvarchar<>e.[First name])
or (ud.usertemplateid=@user_template_surName and ud.value_nvarchar<>e.[Last name])
or (ud.usertemplateid=@user_template_department and udt.value_nvarchar<>e.[Employee Code])
or (ud.usertemplateid=@user_template_designation and udt.value_nvarchar<>e.[Primary Position])
or (ud.usertemplateid=@user_template_LineManager and (lmudt.value_nvarchar<>e.ReportsToEmployeeCode))									
--or (e.[Employee Status] = 'Terminated' and u.state_visible_id='7708B71B-F0D7-4ABF-99B9-81EAFC9286FE')
--or (a.lock_id is not null and e.[Employee Status] != 'Terminated')
or ud.id is null 
then 1
else 0
end ) IsUpdated
from #validEmployeesToImport e
inner join iso_core.t_user u on e.ExistingUserId=u.id
inner join iso_core.t_user_account a on u.id=a.userid
left join iso_core.t_user_definition ud on u.id=ud.userid
left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
left outer join iso_core.t_user lm on ud.value_uniqueidentifier=lm.id
left outer join iso_core.t_user_definition lmud on lm.id=lmud.userid and lmud.usertemplateid=@user_template_department
left outer join iso_core.t_user_definition_translation lmudt on lmud.id=lmudt.userdefinitionid and lmudt.languageid=@languageid
group by e.ExistingUserId
) x
where IsUpdated=0
)
/*Modified 2020-05-01 - Mehrdad - Exclude the invalid records */
or IsFailedForUser = 1
)




--rda added 0702 back old username 

update  #validEmployeesToImport
set [User ID]=SUBSTRING([User ID], 0, charindex(' (', [User ID], 0))
where [User ID] like '%(%'
	
update e
set InsertUpdateUser=1
from #validEmployeesToImport e
inner join iso_core.t_user u on e.ExistingUserId=u.id
left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_LineManager
where 
InsertUpdateUser=0 and isnull(IsFailedForUser,0)=0 
and (ud.id is null or ud.value_uniqueidentifier is null)

--select * from #validEmployeesToImport;
--return

--rda addded thi rule active-deactivate
update e
set InsertUpdateUser=1
from #validEmployeesToImport e
inner join iso_core.t_user u on e.ExistingUserId=u.id
left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_LineManager
where 
 ((e.[Employee Status] = 'Terminated' or [Primary Position]='Pensioner' or [Primary Position]='Pensioners')  and u.state_visible_id='7708B71B-F0D7-4ABF-99B9-81EAFC9286FE')
 or (u.state_visible_id<>'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE' and e.[Employee Status]='Active')



insert into #validUsersToImport 
([User ID],[Email address],[Employee Code],[DTI_MAN_LEVEL - DTI Management Level],UserGroup,UserGroupId,[Primary Position]
,[First name],[Last name],[Employee Status],NatureOfContract,ReportsToEmployeeCode)
select 
distinct
[User ID],
[Email address],
[Employee Code],
[DTI_MAN_LEVEL - DTI Management Level],
UserGroup,UserGroupId,
[Primary Position],
[First name],
[Last name],
[Employee Status],
NatureOfContract,
ReportsToEmployeeCode
from #validEmployeesToImport
where InsertUpdateUser=1

select * from #validEmployeesToImport

set @txt_eventName=N'SP_DataLoadIntoIsometrix_Employees_Users BatchID='+convert(nvarchar(36),@Integration_BatchID)
	
--select * from #validEmployeesToImport
--return;


--------RDA created newUserNotification------------
insert into #NewValidEmployeesToImport  (	[User ID], [Email address])
 select 
 [User ID],
 [Email address]
 from #validEmployeesToImport where ExistingUserId is null and [Email address] is not null and [Email address]!=''
 and [User ID] is not null and  [User ID] !=''
 
 --select * from #NewValidEmployeesToImport
 --return

 declare 
  @body_email nvarchar(max),
  @subject_email nvarchar(max),
  @min int ,
  @max int ,
  @recipent nvarchar(max)

  set @min = (select min(id)  from #NewValidEmployeesToImport)
  set @max = (select max(id)  from #NewValidEmployeesToImport)
  set @body_email='New user has been created.'
  set @subject_email='New user '

  --select [Email address]  from #NewValidEmployeesToImport
  --return
 

while @min<=@max
begin
set @recipent= (select [Email address]  from #NewValidEmployeesToImport where id=@min)
select  @recipent
		EXEC iso_core.spe_sendmail
				@sessionuserid = @sessionuserid
				,@sessionid = @sessionid
				,@proxyuserid = NULL
				,@profile_name = 'IsoMetrixMail' --email profile please see isometrix settings
				,@recipients = @recipent --recipient
				,@copy_recipients = null
				,@blind_copy_recipients = null
				,@from_address = 'system@isometrix.com' -- @fromAddress  ---System email address please see isometrix settings
				,@reply_to = NULL
				,@subject =@subject_email
				,@body = @body_email
				,@body_format = 'HTML'
				,@importance = 'HIGH'
				,@sensitivity = 'Normal'
				,@suppress_result = 1
				,@file_attachments = NULL

 

 set @min=@min+1

end 



---------------------------


--SELECT * FROM 
-- #NewValidEmployeesToImport
-- RETURN;

----------  AccountLockUserInfo  --------------

--declare 
-- @minn int 
--,@maxx int 

--insert into #accountLockUserInfo  (	userid, email)
-- select top 10
-- u.id,
-- u.email
--from iso_core.t_user u 
--left join  iso_core.t_login	l on l.userid = u.id 
--left outer join iso_core.t_user_account a on u.id=a.userid
--where l.id is null 
--and coalesce(a.lock_id, '3028C472-EF64-46DC-AECF-A12B3F45C789')!='3028C472-EF64-46DC-AECF-D34B0F99A31B'
----and u.id in ('E389C27C-F8AC-4002-9217-FBEEA008C3D8', '296429AA-E52D-4E87-A11F-D7F06A13A1DB','0D0E19AA-EE9A-405B-9919-5735BDBF1AA9' );


--set @minn = (select min(id) from #accountLockUserInfo)
--set @maxx = (select max(id) from #accountLockUserInfo)
--set @xml =''

--while @minn<=@maxx
--begin
--Select 
--@xml				=	(
--Select
--try_convert(nvarchar(max),@sessionuserid)							As	N'@sessionuserid'
--,try_convert(nvarchar(max),@sessionid)								As	N'@sessionid'
--,N''																As	N'@proxyuserid'
--,try_convert(nvarchar(max),@languageid)								As	N'@languageid'
--,	(
--		Select 
--		case 
--		when u.id is not null then try_convert(nvarchar(max),u.id)
--		else N''
--		end								As	N'@id'
--		,isnull(try_convert(nvarchar(max),a.id),N'')							As	N'@accountid'
--		,try_convert(nvarchar(max),CONVERT(BINARY(8),a.rv),1) as N'@accountrv'
--		,u.username					As	N'@username'
--		,u.email					As	N'@email'
--		,u.state_visible_Id			As 	N'@state_visible_id'																	--rda added 
--		,N''						As	N'@super'
--		,try_convert(nvarchar(max),@languageid)					As	N'@languageid'
--		,try_convert(nvarchar(max),a.default_interfaceid)		As	N'@interfaceid'	
--		,try_convert(nvarchar(max),isnull(a.senselicenseid,0))		As	N'@senselicenseid'	
--		,u.id						As	N'@referenceid'
--		,case when u.id is not null then convert(nvarchar(max), CONVERT(BINARY(8),u.rv),1) else N'' end			As	N'@rv'
--		,t.id						As	N'@row'	
--		,try_convert(nvarchar(max),@accountLock_adminLocked)						As	N'@account_locked'
--		,N''							As	N'@password_change_enforce'
--		,N''							As	N'@password_cannot_change'
--		,N''							As	N'@password_cannot_expire'
--		,
--			(
--			Select
--			try_convert(nvarchar(max),usertemplateid)					As	N'@usertemplateid'
--			,value														As	N'@value'
--			,id														As	N'@row'
--			,userDefinitionId											As  N'@id'
--			,convert(nvarchar(max), CONVERT(BINARY(8),userDefinitionRv),1)				As  N'@userdefinitionrv'
--			,translationId																as N'@translationid'
--			,convert(nvarchar(max), CONVERT(BINARY(8),translationRv),1)					as N'@translationrv'
--			From
--					(Select 
--					try_convert(nvarchar(max),@user_template_surName)							As	usertemplateid	
--					,ud.value_nvarchar As	value
--					,t.id
--					,ud.id as userDefinitionId
--					,ud.rv as userDefinitionRv
--					,null  as translationId
--					,null  as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_surName
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_firstName) As	usertemplateid	
--					,ud.value_nvarchar As	value
--					,t.id
--					,ud.id as userDefinitionId
--					,ud.rv as userDefinitionRv
--					,null  as translationId
--					,null  as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_firstName
--					Where
--					t.id=@minn
					
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_department) As	usertemplateid	
--					,RIGHT(name,CHARINDEX(' - ',REVERSE(name))-1)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_department
--					left outer join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					left join iso_core.t_user_display udis on u.id=udis.userid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_LineManager) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_uniqueidentifier)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_LineManager
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_JobProfile) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_uniqueidentifier)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_JobProfile
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_Title) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_uniqueidentifier)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_Title
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_alternativemail) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_nvarchar)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_alternativemail
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_mobilenumber) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_nvarchar)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_mobilenumber
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_homenumber) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_nvarchar)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_homenumber
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_homeaddress) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_nvarchar)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_homeaddress
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					Union
--					Select 
--					try_convert(nvarchar(max),@user_template_workaddress) As	usertemplateid	
--					,try_convert(nvarchar(max),ud.value_nvarchar)								     As	value
--					,t.id
--					,ud.id  as userDefinitionId
--					,ud.rv  as userDefinitionRv
--					,udt.id	as translationId
--					,udt.rv as translationRv
--					From
--					#accountLockUserInfo t 
--					inner join iso_core.t_user u on u.id=t.userId
--					left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_workaddress
--					left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
--					Where
--					t.id=@minn
--					) u2
--			For Xml Path(N'definition'), Type
--			)
--From
--#accountLockUserInfo t 
--inner join iso_core.t_user u on u.id=t.userId
--left outer join iso_core.t_user_account a on u.id=a.userid
--where
--t.id=@minn
--Order By
--t.id
--For Xml Path(N'item'), Type
--)
--For Xml Path(N'iso'), Type
--)

--		exec iso_core.spe_user @xml = @xml

--set @minn=@minn+1

--end ;


--select * from #validUsersToImport
--return;


-- select * from #validEmployeesToImport where ExistingUserId is null;
-- return;



if (select count(*) from #validUsersToImport)>0
begin
	
Execute iso_bespoke.sp_BI_Event_Logger  @eventName =@txt_eventName ,@position = N'Start'



while exists (select top 1 id from #validUsersToImport where IsProcessed=0 )
begin


set @id = (select top 1 id from #validUsersToImport where IsProcessed=0  order by id)
set @xml =''

Select 
@xml				=	(
Select
try_convert(nvarchar(max),@sessionuserid)							As	N'@sessionuserid'
,try_convert(nvarchar(max),@sessionid)								As	N'@sessionid'
,N''									As	N'@proxyuserid'
,try_convert(nvarchar(max),@languageid)							As	N'@languageid'
,
(
Select 
case 
when u.id is not null then try_convert(nvarchar(max),u.id)
else N''
end								As	N'@id'
,isnull(try_convert(nvarchar(max),u.accountId),N'')							As	N'@accountid'
,try_convert(nvarchar(max),CONVERT(BINARY(8),u.account_rv),1) as N'@accountrv'
,case when si.[User ID] is not null 
      then si.[User ID]
	  else u.username			end		As	N'@username'

,case when si.[Email address] is null 
      then u.email
	  else si.[Email address]			end		As	N'@email'
,case
    when si.[Employee status]=	'Terminated' or si.[Primary Position] ='Pensioners' or si.[Primary Position] ='Pensioner'
	Then try_convert(nvarchar(max),@state_visible_id_inactive)	 --rda added
	else						 try_convert(nvarchar(max),@state_visible_id_active)	--rda added 					
end As	N'@state_visible_id'																--rda added 
,N''							As	N'@super'
,try_convert(nvarchar(max),@languageid)					As	N'@languageid'
,try_convert(nvarchar(max),isnull(u.default_interfaceid,@user_default_interface))		As	N'@interfaceid'	
,try_convert(nvarchar(max),isnull(u.senselicenseid,0))		As	N'@senselicenseid'	
,si.[id]						As	N'@referenceid'
,case 
when u.id is not null then convert(nvarchar(max), CONVERT(BINARY(8),u.user_rv),1)
else N''
end								As	N'@rv'
,si.[id]						As	N'@row'
-- 0010 - Added old code back and removed RDA code. 
, --Modified 06/29/2021 - RDA - lock all new profiles
case 
when si.[Employee Status] ='Terminated' or si.NatureOfContract in ('10', 'Pensioner' )then try_convert(nvarchar(max),@accountLock_adminLocked)
else N''
end		
--try_convert(nvarchar(max),@accountLock_adminLocked)						
	As	N'@account_locked'
-- 0010 - Added old code back and removed RDA code. 
,N''							As	N'@password_change_enforce'
,N''							As	N'@password_cannot_change'
,N''							As	N'@password_cannot_expire'
,
(
Select
try_convert(nvarchar(max),usertemplateid)					As	N'@usertemplateid'
,value														As	N'@value'
,[id]														As	N'@row'
,userDefinitionId											As  N'@id'
,convert(nvarchar(max), CONVERT(BINARY(8),userDefinitionRv),1)				As  N'@userdefinitionrv'
,translationId																as N'@translationid'
,convert(nvarchar(max), CONVERT(BINARY(8),translationRv),1)					as N'@translationrv'
From
(
Select 
try_convert(nvarchar(max),@user_template_surName)							As	usertemplateid	
,[Last name] As	value
,si1.[id]
,ud.id as userDefinitionId
,ud.rv as userDefinitionRv
,null  as translationId
,null  as translationRv
From
#validUsersToImport si1
left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_surName
Where
si1.id = si.id 
Union
Select 
try_convert(nvarchar(max),@user_template_firstName) As	usertemplateid	
,[First name] As	value
,si1.[id]
,ud.id as userDefinitionId
,ud.rv as userDefinitionRv
,null  as translationId
,null  as translationRv
From
#validUsersToImport si1
left outer join iso_core.t_user_definition ud
on u.id=ud.userid and usertemplateid=@user_template_firstName
Where
si1.id = si.id 
Union
Select 
try_convert(nvarchar(max),@user_template_designation) As	usertemplateid	
,[Primary Position]								      As	value
,si1.[id]
,ud.id  as userDefinitionId
,ud.rv  as userDefinitionRv
,udt.id	as translationId
,udt.rv as translationRv
From
#validUsersToImport si1
left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_designation
left outer join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
Where
si1.id = si.id 
Union
Select 
try_convert(nvarchar(max),@user_template_department) As	usertemplateid	
,[Employee Code]								     As	value
,si1.[id]
,ud.id  as userDefinitionId
,ud.rv  as userDefinitionRv
,udt.id	as translationId
,udt.rv as translationRv
From
#validUsersToImport si1
left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_department
left outer join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
Where
si1.id = si.id 
) u2
For Xml Path(N'definition'), Type
)
From
#validUsersToImport si
--left join iso_core.t_user u on si.[Email address]=u.email rda

left join (
select 
u.id,
u.username,
u.email,
udt.value_nvarchar,
a.id as accountId,
a.default_interfaceid,		
a.senselicenseid,
a.rv as account_rv,
u.rv as user_rv
from 
 iso_core.t_user u 
left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_department
left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid 
left outer join iso_core.t_user_account a on u.id=a.userid
) u on u.value_nvarchar = si.[Employee Code]

where
si.id=@id
Order By
si.id
For Xml Path(N'item'), Type
)
For Xml Path(N'iso'), Type
)

declare @useremail nvarchar(max)


set  @useremail=(select [Email address] from  #validUsersToImport where id=@id)

if exists (select top 1 id from iso_core.t_user where email=@useremail )
begin 

	set @xml =''	
	Select 
	@xml				=	(
	Select
	try_convert(nvarchar(max),@sessionuserid)							As	N'@sessionuserid'
	,try_convert(nvarchar(max),@sessionid)								As	N'@sessionid'
	,N''									As	N'@proxyuserid'
	,try_convert(nvarchar(max),@languageid)							As	N'@languageid'
	,
	(
	Select 
	case 
	when u.id is not null then try_convert(nvarchar(max),u.id)
	else N''
	end								As	N'@id'
	,isnull(try_convert(nvarchar(max),u.accountId),N'')							As	N'@accountid'
	,try_convert(nvarchar(max),CONVERT(BINARY(8),u.account_rv),1) as N'@accountrv'
	,case when si.[User ID] is not null 
		  then si.[User ID]
		  else u.username			end		As	N'@username'

	,case when si.[Email address] is null 
		  then u.email
		  else si.[Email address]			end		As	N'@email'
	,case
		when si.[Employee status]=	'Terminated' or si.[Primary Position] ='Pensioners' or si.[Primary Position] ='Pensioner'
		Then try_convert(nvarchar(max),@state_visible_id_inactive)	 --rda added
		else						 try_convert(nvarchar(max),@state_visible_id_active)	--rda added 					
	end As	N'@state_visible_id'																--rda added 
	,N''							As	N'@super'
	,try_convert(nvarchar(max),@languageid)					As	N'@languageid'
	,try_convert(nvarchar(max),isnull(u.default_interfaceid,@user_default_interface))		As	N'@interfaceid'	
	,try_convert(nvarchar(max),isnull(u.senselicenseid,0))		As	N'@senselicenseid'	
	,si.[id]						As	N'@referenceid'
	,case 
	when u.id is not null then convert(nvarchar(max), CONVERT(BINARY(8),u.user_rv),1)
	else N''
	end								As	N'@rv'
	,si.[id]						As	N'@row'
	-- 0010 - Added old code back and removed RDA code. 
	, --Modified 06/29/2021 - RDA - lock all new profiles
	case 
	when si.[Employee Status] ='Terminated' or si.NatureOfContract in ('10', 'Pensioner' )then try_convert(nvarchar(max),@accountLock_adminLocked)
	else N''
	end		
	--try_convert(nvarchar(max),@accountLock_adminLocked)					
						As	N'@account_locked'
	-- 0010 - Added old code back and removed RDA code. 
	,N''							As	N'@password_change_enforce'
	,N''							As	N'@password_cannot_change'
	,N''							As	N'@password_cannot_expire'
	,
	(
	Select
	try_convert(nvarchar(max),usertemplateid)					As	N'@usertemplateid'
	,value														As	N'@value'
	,[id]														As	N'@row'
	,userDefinitionId											As  N'@id'
	,convert(nvarchar(max), CONVERT(BINARY(8),userDefinitionRv),1)				As  N'@userdefinitionrv'
	,translationId																as N'@translationid'
	,convert(nvarchar(max), CONVERT(BINARY(8),translationRv),1)					as N'@translationrv'
	From
	(
	Select 
	try_convert(nvarchar(max),@user_template_surName)							As	usertemplateid	
	,[Last name] As	value
	,si1.[id]
	,ud.id as userDefinitionId
	,ud.rv as userDefinitionRv
	,null  as translationId
	,null  as translationRv
	From
	#validUsersToImport si1
	left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_surName
	Where
	si1.id = si.id 
	Union
	Select 
	try_convert(nvarchar(max),@user_template_firstName) As	usertemplateid	
	,[First name] As	value
	,si1.[id]
	,ud.id as userDefinitionId
	,ud.rv as userDefinitionRv
	,null  as translationId
	,null  as translationRv
	From
	#validUsersToImport si1
	left outer join iso_core.t_user_definition ud
	on u.id=ud.userid and usertemplateid=@user_template_firstName
	Where
	si1.id = si.id 
	Union
	Select 
	try_convert(nvarchar(max),@user_template_designation) As	usertemplateid	
	,[Primary Position]								      As	value
	,si1.[id]
	,ud.id  as userDefinitionId
	,ud.rv  as userDefinitionRv
	,udt.id	as translationId
	,udt.rv as translationRv
	From
	#validUsersToImport si1
	left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_designation
	left outer join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
	Where
	si1.id = si.id 
	Union
	Select 
	try_convert(nvarchar(max),@user_template_department) As	usertemplateid	
	,[Employee Code]								     As	value
	,si1.[id]
	,ud.id  as userDefinitionId
	,ud.rv  as userDefinitionRv
	,udt.id	as translationId
	,udt.rv as translationRv
	From
	#validUsersToImport si1
	left outer join iso_core.t_user_definition ud on u.id=ud.userid and usertemplateid=@user_template_department
	left outer join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid
	Where
	si1.id = si.id 
	) u2
	For Xml Path(N'definition'), Type
	)
	From
	#validUsersToImport si
	--left join iso_core.t_user u on si.[Email address]=u.email rda

	left join (
	select 
	u.id,
	u.username,
	u.email,
	--udt.value_nvarchar,
	a.id as accountId,
	a.default_interfaceid,		
	a.senselicenseid,
	a.rv as account_rv,
	u.rv as user_rv
	from 
	 iso_core.t_user u 
	--left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_department
	--left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid 
	left outer join iso_core.t_user_account a on u.id=a.userid
	) u on u.email = si.[Email address]

	where
	si.id=@id
	Order By
	si.id
	For Xml Path(N'item'), Type
	)
	For Xml Path(N'iso'), Type
	)
	
end

	
--select * from #validUsersToImport;
--select @xml;
--return;



if (@bit_bi_debug = 1)
begin
select *
from #validUsersToImport
where id=@id

select @xml  as UsersXML
end
else
begin
							
begin try 
select @xml
Exec iso_core.spe_user
@xml				=	@xml
	
	
end try
begin catch
								
update #validUsersToImport set IsFailedInUser=1 where id=@id
								
update iso_bespoke.t_integration_saec_employees set IsFailedForUser=1,FailureReasonForUser='Failed in importing/updating in users, Error= '+ERROR_MESSAGE()
where EmployeeCode=(select [Employee Code] from #validUsersToImport where id=@id) and isnull(IsFailedForUser,0)=0

Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Error'
				
end catch
							
end



--if (@bit_bi_debug = 1)

--select * from #validUsersToImport;
--select @xml;
--return;

--select 'Oyun'
--return

update #validUsersToImport
set IsProcessed=1
where id=@id
end /* while */
Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'End'
end 


/* if (select count(*) from #validUsersToImport)>0*/
--*/
/* for updating users line manager one by one and find the exception
declare @employeeCode as int
while (select count(*) from #validEmployeesToImport where InsertUpdateUser=1 and IsIntegrated=0)>0
begin
set @employeeCode = 0

select top 1 @employeeCode=[Employee Code]
from #validEmployeesToImport
where InsertUpdateUser=1 and IsIntegrated=0 
		
	s	

print @employeeCode

update #validEmployeesToImport
set ReadyToIntegrate=1
where [Employee Code]=@employeeCode



select * from #validEmployeesToImport where InsertUpdateUser=1 and ReadyToIntegrate=1
--return
------*/
--select * from #validEmployeesToImport where InsertUpdateUser=1 and ReadyToIntegrate=1
--return			

update  #validUsersToImport
	set IsProcessed=0
	where IsFailedInUser=0
						
	set @txt_eventName=N'SP_DataLoadIntoIsometrix_Employees_Users_UpdatingLineManager BatchID='+convert(nvarchar(36),@Integration_BatchID)

	
					
	if (select count(*) from #validUsersToImport where IsProcessed=0)>0 
	begin
				
	Execute iso_bespoke.sp_BI_Event_Logger  @eventName =@txt_eventName,@position = N'Start'

		while exists (select top 1 id from #validUsersToImport where IsProcessed=0)
		begin
			set @id = (select top 1 id from #validUsersToImport where IsProcessed=0 order by id)
			Select 
				@xml				=	(
Select
try_convert(nvarchar(max),@sessionuserid)							As	N'@sessionuserid'
,try_convert(nvarchar(max),@sessionid)								As	N'@sessionid'
,N''									As	N'@proxyuserid'
,try_convert(nvarchar(max),@languageid)							As	N'@languageid'
,
(
Select 
case 
when u.id is not null then try_convert(nvarchar(max),u.id)
else N''
end								As	N'@id'
,isnull(try_convert(nvarchar(max),u.id),N'')							As	N'@accountid'
,try_convert(nvarchar(max),CONVERT(BINARY(8),u.rv),1) as N'@accountrv'
,case when si.[User ID] is null 
      then u.username
	  else si.[User ID]			end		As	N'@username'

,case when si.[Email address] is null 
      then u.email
	  else si.[Email address]			end		As	N'@email'
,case
    when si.[Employee status]=	'Terminated' or si.[Primary Position] ='Pensioners' or si.[Primary Position] ='Pensioner'
	Then try_convert(nvarchar(max),@state_visible_id_inactive)	 --rda added
	else						 try_convert(nvarchar(max),@state_visible_id_active)	--rda added 					
end As	N'@state_visible_id'																--rda added 
,N''							As	N'@super'
,try_convert(nvarchar(max),@languageid)					As	N'@languageid'
,try_convert(nvarchar(max),isnull(u.default_interfaceid,@user_default_interface))		As	N'@interfaceid'	
,try_convert(nvarchar(max),isnull(u.senselicenseid,0))		As	N'@senselicenseid'	
,si.[id]						As	N'@referenceid'
,case 
when u.id is not null then convert(nvarchar(max), CONVERT(BINARY(8),u.rv),1)
else N''
end								As	N'@rv'
,si.[id]						As	N'@row'
-- 0010 - Added old code back and removed RDA code. 
, --Modified 06/29/2021 - RDA - lock all new profiles
case 
when si.[Employee Status] ='Terminated' or si.NatureOfContract in ('10', 'Pensioner' )then try_convert(nvarchar(max),@accountLock_adminLocked)
else N''
end		
--try_convert(nvarchar(max),@accountLock_adminLocked)						
										As	N'@account_locked'
-- 0010 - Added old code back and removed RDA code. 
,N''							As	N'@password_change_enforce'
,N''							As	N'@password_cannot_change'
,N''							As	N'@password_cannot_expire'
,
	(
	Select 
	usertemplateid					As	N'@usertemplateid'
	,value							As	N'@value'
	,[id]							As	N'@row'
	,userDefinitionId				As  N'@id'
	,convert(nvarchar(max), CONVERT(BINARY(8),userDefinitionRv),1)				As  N'@userdefinitionrv'
	From
	(
	Select distinct
		try_convert(nvarchar(max),@user_template_LineManager)				As	usertemplateid	
		,u1.userid									As	value
		,si1.[id]
		,ud.id as userDefinitionId
		,ud.rv as userDefinitionRv
	From
		#validUsersToImport si1
		cross apply(select top 1 lmud.userid
					from iso_core.t_user_definition lmud
					left outer join iso_core.t_user_definition_translation lmudt
					on lmud.id=lmudt.userdefinitionid and lmudt.languageid=@languageid
					where lmud.usertemplateid=@user_template_department and 
					isnull(lmud.value_nvarchar,lmudt.value_nvarchar)=si.ReportsToEmployeeCode
					) u1
		left outer join iso_core.t_user_definition ud
		on u.id=ud.userid and ud.usertemplateid=@user_template_LineManager
	Where
		si1.id = si.id 
	) u2
	For Xml Path(N'definition'), Type

	)
	From
	#validUsersToImport si
	left join (
select 
u.id,
u.username,
u.email,
udt.value_nvarchar,
a.id as accountId,
a.default_interfaceid,		
a.senselicenseid,
a.rv
from 
 iso_core.t_user u 
left join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_department
left join iso_core.t_user_definition_translation udt on ud.id=udt.userdefinitionid and udt.languageid=@languageid 
left outer join iso_core.t_user_account a on u.id=a.userid
) u on u.value_nvarchar = si.[Employee Code]
where
si.id=@id
Order By
si.id
For Xml Path(N'item'), Type
)
For Xml Path(N'iso'), Type
)


if (@bit_bi_debug = 1)
begin
select @xml as UserXML_Linemanager
--return
end
else
begin
							
begin try 
Exec iso_core.spe_user
@xml				=	@xml	
						
end try
begin catch
update #validUsersToImport
set IsFailedInLineManager=1
where id=@id
								
update iso_bespoke.t_integration_saec_employees
set IsFailedForUser=1
,FailureReasonForUser='Successfully imported/updated in user, but in assigning line manager failed, Error= '+ ERROR_MESSAGE()
where EmployeeCode=(select [Employee Code] from #validUsersToImport where id=@id) and isnull(IsFailedForUser,0)=0

Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Error'
end catch
							
end --if (@bit_bi_debug = 1)
						
update #validUsersToImport
set IsProcessed=1
where id=@id

end --while	
	Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'End'	
end /* if @bit_continue = 1 and (select count(*) from #validEmployeesToImport where InsertUpdateUser=1)>0*/
	
	
--inserting user security
				
Create Table #UserList 
(
	ID				BigInt Identity(1,1)
	,UserId			UniqueIdentifier
	,Email			Nvarchar(max)
	,Row			BigInt
	,usergroupid	UniqueIdentifier
	,UserGroup		Nvarchar(Max)
)

Insert into #UserList 
Select distinct
a.id As UserID
,a.email
,a.sq As [Row]
,b.UserGroupId
,b.UserGroup
		
From
iso_core.t_user a
inner Join #validUsersToImport b On b.[User ID] = a.username
left outer join iso_core.t_user_security s on a.id=s.userid
where
s.id is null 


declare @curNewUserRow int
declare @maxNewUserRow int

declare @curNewUserPermissionRow int
declare @maxNewUserPermissionRow int

declare @currentNewUserID uniqueidentifier

declare @currentNewLevelviewID		uniqueidentifier
declare @currentNewUserGroupID		uniqueidentifier

if (@bit_bi_debug = 1)
begin 
	select * 
	from #UserList
end
else 
if (select count(*) from #UserList)>0
begin

	--JJ Prinsloo 0008: This section needs to be thoroughly tested for existing users

	set @txt_eventName=N'SP_DataLoadIntoIsometrix_Employees_Users_Security BatchID='+convert(nvarchar(36),@Integration_BatchID)
	Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Start'

	begin try
		
		--JJ Prinsloo 0008 Removed as direct insert to core tables is not allowed

		--insert into iso_core.t_user_security (userid,usergroupid,levelid,viewid,DV,inheritdown)

		--select 
		--	U.UserID,u.usergroupid,LevelID,ViewID,GETDATE(),0
		--From
		--	#UserList u
		--cross join 
		--(
		--	select 
		--		l.id levelId, v.id viewId
		--	from 
		--		iso_core.t_level l
		--	cross join 
		--		iso_core.t_view v
		--	where 
		--		v.state_visible_id = @state_visible_id_active
		--	and 
		--		l.state_visible_id = @state_visible_id_active
		--) levelView

		--FIN JJ Prinsloo 0008

		--JJ Prinsloo 0008: Added this to replace the direct core table insert. THIS HAS TO BE PROPERLY TESTED TO ENSURE IT MEETS THE REQUIREMENT
		--JJ Prinsloo 0008: TEST PERFORMANCE ON THIS NEW METHOD AS WELL
		--JJ Prinsloo 0008: we are essentially giving all users from #validUsersToImport which already exists in the system, all permissions to all levels and views.
		--JJ Prinsloo 0008: is this correct?

		set @curNewUserRow = (select min(ID) from #UserList)
		set @maxNewUserRow = (select max(ID) from #UserList)

		while @curNewUserRow <= @maxNewUserRow
		begin
			set @currentNewUserID = (select UserId from #UserList where id = @curNewUserRow)
			set @currentNewUserGroupID = (select usergroupid from #UserList where id = @curNewUserRow)

			DROP TABLE IF EXISTS #temp_LevelView_New
			create table #temp_LevelView_New(levelviewid NVARCHAR(max),id INT IDENTITY(1,1))

			insert into #temp_LevelView_New(LevelViewID)
				SELECT distinct id from iso_core.t_level_view where isactive = 1
			
			set @curNewUserPermissionRow = (select min(id) from #temp_LevelView_New)
			set @maxNewUserPermissionRow = (select max(id) from #temp_LevelView_New)

			while @curNewUserPermissionRow <= @maxNewUserPermissionRow
			begin

				set @currentNewLevelviewID	= (select levelviewid from #temp_LevelView_New where id = @curNewUserPermissionRow)

				-- 0009 - Check if permissions exist before inserting them.
				if  not exists (
								SELECT	 us.id
											,us.rv
											,us.userid
											,lv.LevelId
											,lv.ViewId
											,us.UserGroupId
		
									FROM 
											iso_core.UserSecurity us
										left join iso_core.LevelView lv
											on us.levelviewid = lv.id
									where	
											us.LevelViewId = @currentNewLevelviewID
										and
											us.UserId		=	@currentNewUserID
										and
											us.UserGroupId	=	@currentNewUserGroupID
										
								)
				begin


					exec [iso_core].[UserSecurityCreate]
							@SessionUserId	= @sessionuserid, 
							@SessionId		= @sessionid, 
							@ProxyUserId	= null, 
							@UserId			= @currentNewUserID, 
							@LevelViewId	= @currentNewLevelviewID, 
							@UserGroupId	= @currentNewUserGroupID

				end

				set @curNewUserPermissionRow = @curNewUserPermissionRow + 1
			end

			set @curNewUserRow = @curNewUserRow + 1
		end
		
		--FIN JJ Prinsloo 0008

		Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Success'
	end try
	begin catch						
		Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Error'
	end catch
	
	Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'End'
end
	
update iso_bespoke.t_integration_saec_employees
set IsImportedInUsers=1
where BatchId=@Integration_BatchID 
and EmployeeCode in (
select [Employee Code] 
from #validUsersToImport
														
)
and isnull(IsFailedForUser,0)=0


--- RDA Created User Basic Permission
DECLARE
  @count1 int ,
  @count2 int ,
  @newUserId NVARCHAR(max)=''

  set @count1 = (select min(n.id)  from #NewValidEmployeesToImport n inner join iso_core.t_user u on u.email=n.[Email address])
  set @count2 = (select max(n.id)  from #NewValidEmployeesToImport n inner join iso_core.t_user u on u.email=n.[Email address])
 
 select u.id as userId  from #NewValidEmployeesToImport n inner join iso_core.t_user u on u.email=n.[Email address] where n.id=@count1
--return;

while @count1<=@count2
begin
set @newUserId= (select u.id  from #NewValidEmployeesToImport n inner join iso_core.t_user u on u.email=n.[Email address] where n.id=@count1)

	--JJ Prinsloo 0008: This section needs to be thoroughly tested for existing users

	--JJ Prinsloo 0008: removed due to refactoring of old proc (iso_core.spe_user_security) to new Proc ([iso_core].[UserSecurityCreate])
	--DECLARE @levelview NVARCHAR(max)='<iso sessionuserid="a0f23db3-e96a-4e31-9c0a-b411663fcca0" sessionid="CA001ED8-C609-4235-A8BE-3FBD4B653FF5" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4">
	--  <item userid="'+@newUserId+'" row="1">'

	--DROP TABLE IF EXISTS #temp_view
	--create table #temp_view(viewid NVARCHAR(max),id INT IDENTITY(1,1))

	--insert into #temp_view(viewid)
	--	SELECT DISTINCT id FROM iso_core.t_view 
	--	WHERE state_visible_id='7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'

	--FIN: JJ Prinsloo 0008

	DROP TABLE IF EXISTS #temp_LevelView
	create table #temp_LevelView(levelviewid NVARCHAR(max),id INT IDENTITY(1,1))

	insert into #temp_LevelView(LevelViewID)
		SELECT distinct id from iso_core.t_level_view where levelid = '4CEE9A75-7667-44E9-A0C1-77AD5092E86C' and isactive = 1


	DECLARE @counter1				INT,
			@viewnumber				INT,
			@currentLevelview		uniqueidentifier,
			@currentUserGroupID		uniqueidentifier = 'FB99D5C5-07E2-4631-811C-2AC24CAC4164'

		SET @viewnumber=(SELECT COUNT(*) FROM #temp_LevelView)
		SET @counter1=1

		WHILE @counter1<=@viewnumber
		BEGIN
			--JJ Prinsloo 0008: removed due to refactoring of old proc (iso_core.spe_user_security) to new Proc ([iso_core].[UserSecurityCreate])
			--SET @currentview=(SELECT viewid FROM #temp_view WHERE id=@counter1)
			

			--			SET @levelview= @levelview+'<security id="" levelid="4CEE9A75-7667-44E9-A0C1-77AD5092E86C"
			--			viewid="'+@currentview+'" usergroupid="FB99D5C5-07E2-4631-811C-2AC24CAC4164" inheritdown="1" dv="" row="1" checked="1" 
			--			retain_child_permissions="" apply_all=""/>'


			--SET @counter1=@counter1+1
			--end

			--SET @levelview=@levelview+'</item>
	 --		</iso>'

	  

			--SET @xml=@levelview
			--select  @xml
			----return;

			----set level,view group to current user
			--exec iso_core.spe_user_security @xml =  @xml

			--FIN: JJ Prinsloo 0008

			SET @currentLevelview=(SELECT LevelViewID FROM #temp_LevelView WHERE id=@counter1)
			-- 0009 - Check if permissions exist before inserting them.
			if  not exists (
							SELECT	 us.id
										,us.rv
										,us.userid
										,lv.LevelId
										,lv.ViewId
										,us.UserGroupId
		
								FROM 
										iso_core.UserSecurity us
									left join iso_core.LevelView lv
										on us.levelviewid = lv.id
								where	
										us.LevelViewId = @currentLevelview
									and
										us.UserId		=	@newUserId
									and
										us.UserGroupId	=	@currentUserGroupID
										
							)
			begin

				exec [iso_core].[UserSecurityCreate]
					@SessionUserId	= @sessionuserid, 
					@SessionId		= @sessionid, 
					@ProxyUserId	= null, 
					@UserId			= @newUserId, 
					@LevelViewId	= @currentLevelview, 
					@UserGroupId	= @currentUserGroupID

			end
			-- 0009 - Check if permissions exist before inserting them.

			SET @counter1=@counter1+1
		end

		--JJ Prinsloo 0008: Removed due to refactoring
		--SET @xml=@levelview
		--select  @xml
		----return;

		--set level,view group to current user
		--exec iso_core.spe_user_security @xml =  @xml
		--FIN: JJ Prinsloo 0008

	set @count1=@count1+1

end 


	
--update iso_bespoke.t_integration_saec_employees set IsFailedForStakeholder=1,FailureReasonForStackeholderIndividual='Pensioner'
--where 
--batchid=@Integration_BatchID
--and JobTitleShortDesc = 'Pensioners'

--update iso_bespoke.t_integration_saec_employees set IsFailedForUser=1,FailureReasonForUser='Pensioner'
--where batchid=@Integration_BatchID and JobTitleShortDesc = 'Pensioners'

			
/***********************************************************************************************************************/
-------------------------------------------Import for Users--------------------------------------------------------------
/***********************************************************************************************************************/
	
/***********************************************************************************************************************/
-----------------------------------Import for Stakeholder Individual-----------------------------------------------------
/***********************************************************************************************************************/
				
delete #validEmployeesToImport where IsFailedForStakeholder=1

				

set @txt_eventName=N'SP_DataLoadIntoIsometrix_Employees_StakeholderIndividual BatchID='+convert(nvarchar(36),@Integration_BatchID)
If (Select Count(*) From #validEmployeesToImport) > 0 
Begin

Select * From #validEmployeesToImport
set @addInfoText ='processing for Stakeholder individuals has been started, there are '
+convert(nvarchar(max),(select count(distinct [Employee Code]) from #validEmployeesToImport )) +' valid Stakeholder individuals to be processed,'
+convert(nvarchar(max),(select count(distinct [Employee Code]) from #validEmployeesToImport where recordId is not null)) +' existing Stakeholder individuals,'
+convert(nvarchar(max),(select count(distinct [Employee Code]) from #validEmployeesToImport where recordId is null )) +' new Stakeholder individuals'
exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='under processing',@AdditionalInformation=@addInfoText,@Name='Employees'
				

						
Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Start'	


						
Select 
@int_batchid = isnull(max(batchid),0) + 1 
From 
iso_trans.t_import_item with (nolock)

Insert Into iso_trans.t_import_item
(
batchid
,id
,moduleid
,instanceid
,processflowid
,skipevent
,[row]
,recordnumber
,dv
)
select 
@int_batchid 
,a.recordId
,@si_moduleid
,@si_instanceid
,@processflowid_si_edit_phase
,1
,a.id
,isnull(a.recordnumber,0)
,isnull(a.dv,'')
From
#validEmployeesToImport a		
	
			
insert into iso_trans.t_import_item_data 
(
batchid
,id
,moduledefinitionid
,[identifier]
,isurl
,hyperlink_title
,[value]
,hierarchy_level
,languageid
,fileid
,fileid_secondary
,[row]
)
Select
@int_batchid
,null
,@moddef_si_applicablebusinessunits
,'applicablebusinessunits'
,0
,null				
,convert(nvarchar(max),@SAEC)
,1
,@languageid
,null
,null
,a.id
From
#validEmployeesToImport a
Union
Select
@int_batchid
,null
,@moddef_si_applicableimpacttypes
,'applicableimpacttypes'
,0
,null				
,(select top 1 convert(nvarchar(max),sit.sourceitemid) from iso_trans.t_source_item_text sit where sit.languageid = @languageid and sit.sourceid = @sourceid_viewlist and sit.sourceitemid = x.id )
,(select top 1 sit.hierarchy.GetLevel() from iso_trans.t_source_item_text sit where sit.languageid = @languageid and sit.sourceid = @sourceid_viewlist and sit.sourceitemid = x.id) 
,null
,null
,null
,a.id
From
#validEmployeesToImport a
CROSS APPLY
(
SELECT 
DISTINCT v.id 
FROM 
iso_core.t_view v
WHERE 
v.state_visible_id = @state_visible_id_active
) x
Union

Select
@int_batchid
,null
,@moddef_si_firstname
,'firstname'
,0
,null				
,rtrim(ltrim(a.[First name]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_lastname
,'lastname'
,0
,null				
,rtrim(ltrim(a.[Last name]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_fullname
,'fullname'
,0
,null				
,concat (rtrim(ltrim(a.[First name])), ' ', rtrim(ltrim(a.[Last name])), ' - ', rtrim(ltrim(a.[Primary Position])), ' - ', rtrim(ltrim(a.[Employee Code])))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union			

Select
@int_batchid
,null
,@moddef_si_identificationnumber
,'identificationnumber'
,0
,null				
,rtrim(ltrim(a.[Employee Code]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_status
,'Status'
,0
,null				
,case 
when a.[Employee Status] = 'Active' and lower(a.[Primary Position]) not like '%pensioner%'then convert(nvarchar(max),@src_activeinactive_active)
when a.[Employee Status] ='Terminated' or lower(a.[Primary Position])  like '%pensioner%'  or a.NatureOfContract in ('Pensioner','10') then convert(nvarchar(max),@src_activeinactive_inactive)
end
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union
			
Select
@int_batchid
,null
,@moddef_si_stakeholdercategories
,'stakeholdercategories'
,0
,null				
,(select top 1 convert(nvarchar(max),sit.sourceitemid) from iso_trans.t_source_item_text sit where sit.languageid = @languageid and sit.sourceid = @sourceid_stakeholderscategory and sit.display_full = 'Employee' )
,(select top 1 sit.hierarchy.GetLevel() from iso_trans.t_source_item_text sit where sit.languageid = @languageid and sit.sourceid = @sourceid_stakeholderscategory and sit.display_full = 'Employee' )
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_joblevel
,'joblevel'
,0
,null				
,rtrim(ltrim(a.[DTI_MAN_LEVEL - DTI Management Level]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_designation
,'designation'
,0
,null				
,rtrim(ltrim(a.[Primary Position]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_startDate
,'Start date'
,0
,null				
,convert(nvarchar(30),convert(datetime,a.[Date Engaged]),121)
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_dateofbirth
,'dateofbirth'
,0
,null				
,convert(nvarchar(30),convert(datetime,a.[Birth Date]),121)
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_age
,'age'
,0
,null				
,convert(nvarchar(max), (CONVERT(int,CONVERT(char(8),Getdate(),112))- replace(try_convert(date,a.[Birth Date],103),'-','') )/10000 )
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_gender
,'gender'
,0
,null				
,case 
when a.[Gender] = 'Male' then convert(nvarchar(max),@src_si_Gender_Male)
when a.[Gender] = 'Female' then convert(nvarchar(max),@src_si_Gender_Female)
end
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_hiddenbiimportintegrationrecord
,'Hidden_BI_ImportIntegrationRecord'
,0
,null				
,convert(nvarchar(max),@src_yesno10_yes)
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
union
			
Select
@int_batchid
,null
,@moddef_si_username
,'username'
,0
,null				
,rtrim(ltrim(a.[User ID]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_Z_Username
,'Z_Username'
,0
,null				
,rtrim(ltrim(a.[User ID]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_emailaddress
,'emailaddress'
,0
,null				
,rtrim(ltrim(a.[Email address]))
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Union

Select
@int_batchid
,null
,@moddef_si_linemanager
,'linemanager'
,0
,null				
,convert(nvarchar(max),ud.value_uniqueidentifier)
,null
,null
,null
,null
,a.id
From
#validEmployeesToImport a
Join iso_core.t_user u on a.[User ID]=u.username
join iso_core.t_user_definition ud on u.id=ud.userid and ud.usertemplateid=@user_template_LineManager
							
--  Remove stakeholders 

--declare @p1 iso_trans.tt_module_data_item

--insert into @p1(id, moduleid, instanceid)
--select m.id,m.moduleid,m.instanceid
--from 
--iso_trans.t_module m 
--inner join iso_trans.t_module_data  d on d.recordid=m.id and d.moduledefinitionid=@moddef_si_identificationnumber
--inner join iso_bespoke.t_integration_saec_employees  e on e.EmployeeCode=d.value_nvarchar 
--where 
--m.instanceId=@si_instanceid
--and (lower(e.JobTitleShortDesc) like '%pensioner%' )
--and e.BatchId=@Integration_BatchID

--exec iso_trans.spd_module_data_tvp @tvp_item=@p1,@input_sessionuserid='A0F23DB3-E96A-4E31-9C0A-B411663FCCA0',
--@input_sessionid=N'CA001ED8-C609-4235-A8BE-3FBD4B653FF5',
--@input_proxyuserid=NULL,@input_languageid='A50A7F35-56F8-451E-82D9-946BD9ADEDB4';





					
--checking the changes
	
Insert #t_updated_records
(
recordid
,moduledefinitionid
,SAEC_source_value
,rowid
)
Select
a.id
,a1.moduledefinitionid
,a1.value
,a1.rowid
From
iso_trans.t_import_item a
Join iso_trans.t_import_item_data a1 on a1.row= a.row
Where
a.batchid=@int_batchid and a1.batchid=@int_batchid
and a.id is not null
and a1.moduledefinitionid in (@moddef_si_firstname
,@moddef_si_lastname
,@moddef_si_fullname
,@moddef_si_status
,@moddef_si_joblevel
,@moddef_si_designation
,@moddef_si_dateofbirth
,@moddef_si_age
,@moddef_si_gender
,@moddef_si_linemanager
,@moddef_si_emailaddress
,@moddef_si_startDate
,@moddef_si_username
,@moddef_si_Z_Username
,@moddef_si_applicablebusinessunits
,@moddef_si_applicableimpacttypes
,@moddef_si_stakeholdercategories)
			
			
update up
set Isometrix_current_value =	isnull(convert(nvarchar(max),value_bit),'')
+isnull(convert(nvarchar(max),value_datetime),'')
+isnull(convert(nvarchar(max),value_decimal),'')
+isnull(convert(nvarchar(max),value_geography),'')
+isnull(convert(nvarchar(max),value_nvarchar),'')
+isnull(convert(nvarchar(max),value_time),'')
+isnull(convert(nvarchar(max),value_uniqueidentifier),'')
From
#t_updated_records up
Left Join iso_trans.t_module_data a1 on a1.recordid = up.recordid and up.moduledefinitionid=a1.moduledefinitionid
and a1.moduledefinitionid in (@moddef_si_firstname
,@moddef_si_lastname
,@moddef_si_fullname
,@moddef_si_status
,@moddef_si_joblevel
,@moddef_si_designation
,@moddef_si_dateofbirth
,@moddef_si_age
,@moddef_si_gender
,@moddef_si_linemanager
,@moddef_si_emailaddress
,@moddef_si_startDate
,@moddef_si_username
,@moddef_si_Z_Username)
				
					
--multi-select values
update up
set Isometrix_current_value =	isnull(convert(nvarchar(max),value_uniqueidentifier),'')
From
#t_updated_records up
Left Join iso_trans.t_module_data a1 on a1.recordid = up.recordid and up.moduledefinitionid=a1.moduledefinitionid
				
and up.SAEC_source_value=isnull(convert(nvarchar(max),a1.value_uniqueidentifier),'')
where up.moduledefinitionid in (
@moddef_si_applicablebusinessunits
,@moddef_si_applicableimpacttypes
,@moddef_si_stakeholdercategories
)
			
update #t_updated_records
set DefinitionUpdated = 1
where SAEC_source_value <> Isometrix_current_value

update up
set DefinitionUpdated=1
from #t_updated_records up
inner join #t_updated_records up1
on up.recordid=up1.recordid and up.moduledefinitionid=up1.moduledefinitionid and up1.DefinitionUpdated=1
where up.DefinitionUpdated=0 	and up.moduledefinitionid in (
		@moddef_si_applicablebusinessunits
		,@moddef_si_applicableimpacttypes
		,@moddef_si_stakeholdercategories
		)
			

update #t_updated_records
set RecordUpdated = 1
where recordid in (select recordid from #t_updated_records where DefinitionUpdated=1)


			
--/*
--delete records which are not updated
delete from iso_trans.t_import_item where batchid=@int_batchid and id in (select distinct recordid from #t_updated_records where RecordUpdated = 0)

delete from iso_trans.t_import_item_data  
where batchid=@int_batchid and (row not in (select row from iso_trans.t_import_item where batchid=@int_batchid) or rowid  in (select rowid from #t_updated_records where DefinitionUpdated=0))

--delete records which cannot be updated
delete from iso_trans.t_import_item_data 
where batchid=@int_batchid and row in (select row from iso_trans.t_import_item where batchid=@int_batchid and id is not null) 
and moduledefinitionid in  (
@moddef_si_identificationnumber	
)
			
delete from iso_trans.t_import_item_data where batchid=@int_batchid and moduledefinitionid=@moddef_si_hiddenbiimportintegrationrecord 
										 and row in (select row from iso_trans.t_import_item where batchid=@int_batchid and id is not null)
						
delete from iso_trans.t_import_item_data where batchid=@int_batchid and [row] is null
delete from iso_trans.t_import_item_data where batchid=@int_batchid and value is null
delete from iso_trans.t_import_item_data where batchid=@int_batchid and value = N''

--delete duplicate rows if any
delete x from 
(
select 
*, rn=row_number() over (partition by [row] order by [row])
from 
iso_trans.t_import_item
where 
batchid=@int_batchid 
) x
where 
rn > 1;


Print 'Deleting rows without data'
delete from iso_trans.t_import_item
where batchid=@int_batchid and [row] not in (select distinct [row] from iso_trans.t_import_item_data where batchid=@int_batchid) 

--select * from iso_trans.t_import_item where batchid=@int_batchid
--select * from iso_trans.t_import_item_data where batchid=@int_batchid
--return
	
If (Select Count(*) From iso_trans.t_import_item_data where batchid = @int_batchid ) > 0
Begin
declare @counter int
while exists (select top 1 id from iso_trans.t_import_item			where batchid = @int_batchid)
begin
set @counter = (select top 1 row from iso_trans.t_import_item			where batchid = @int_batchid order by row)

begin try
delete @tvp_item
delete @tvp_item_data
									
INSERT into @tvp_item 
(
[id]
,[moduleid]
,[instanceid]
,[processflowid]
,[recordnumber]
,[dv]
,[row]
,[skipevent]
,[eventinstanceid]
,[eventrecordid]
,[checkliststatusid]
)
select 
id
,moduleid
,instanceid
,processflowid
,recordnumber
,dv
,1
,1
,null
,null
,null
from iso_trans.t_import_item
where batchid=@int_batchid and row=@counter

INSERT  into @tvp_item_data 
(
[id]
,[moduledefinitionid]
,[identifier]
,[isurl]
,[hyperlink_title]
,[value]
,[hierarchy_level]
,[languageid]
,[fileid]
,[fileid_secondary]
,[row]
)
select 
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
,1
from iso_trans.t_import_item_data
where batchid=@int_batchid and row=@counter


If @bit_bi_debug = 1
Begin

select * from iso_trans.t_import_item			where batchid = @int_batchid order by row
select * from iso_trans.t_import_item_data			where batchid = @int_batchid order by row,moduledefinitionid
									
select id,recordnumber ,count(*) 
from iso_trans.t_import_item			
where batchid = @int_batchid 
group by id,recordnumber
having count(*)>1

End /* If @bit_bi_debug = 1 */
Else If @bit_bi_debug = 0
begin
 										
EXEC iso_trans.spe_module_data_tvp 
@input_sessionuserid = @sessionuserid
,@input_sessionid = @sessionid
,@input_proxyuserid = NULL
,@input_languageid = @languageid
,@tvp_item_data = @tvp_item_data
,@tvp_item = @tvp_item
										
--Exec iso_trans.spe_module_data_import_V4_11_1
--Exec iso_trans.spe_module_data_import
--					  @input_sessionuserid                   = @sessionuserid
--      											, @input_sessionid                       = @sessionid
--								, @input_proxyuserid                     = null
--								, @input_languageid                      = @languageid
--										, @skip_materialization                  = 1
--   												, @skip_events                           = 1
--   												, @skip_notifications                    = 1
--  												, @batchid                               = @int_batchid
					
										
End /* Else If @debug = 0 */
end try
							
begin catch
									
update iso_bespoke.t_integration_saec_employees
set IsFailedForStakeholder=1, FailureReasonForStackeholderIndividual=ERROR_MESSAGE()
where BatchId=@Integration_BatchID and isnull(IsFailedForStakeholder,0)=0 and EmployeeCode = (select [Employee Code] from #validEmployeesToImport where id=@counter)

--set @addInfoText = 'users are processed completely , but the process in Stakeholder individuals has been finished with failure, Error= '+ERROR_MESSAGE()
--exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='under processing',@AdditionalInformation=@addInfoText,@Name='Employees'
Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Error'
end catch

delete from iso_trans.t_import_item				where batchid=@int_batchid	and row = @counter
delete from iso_trans.t_import_item_data		where batchid=@int_batchid	and row = @counter
end --while loop
End /* If (Select Count(*) From iso_trans.t_import_item_data where batchid = @int_batchid ) > 0 */
	
	
delete from iso_trans.t_import_item				where batchid=@int_batchid
delete from iso_trans.t_import_item_data		where batchid=@int_batchid

Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'end'
end	
set @txt_eventName=N'SP_DataLoadIntoIsometrix_Employees BatchID='+convert(nvarchar(36),@Integration_BatchID)


Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'end'

exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='processed',@Name='Employees'
	
			

end try
begin catch
Execute iso_bespoke.sp_BI_Event_Logger  @eventName = @txt_eventName,@position = N'Error'
exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='process finished with failure',@Name='Employees'
end catch	
						
end --	While loop -main
if (@bit_bi_debug=1)
exec [iso_bespoke].[SP_InsertUpdate_integration_saec] @BatchId =@Integration_BatchID,@BatchStatus ='received',@Name='Employees'
			
	
--rebuilding source
--insert into @tvp_sourceid  (id, resetall)
--select sourceid ,0 
--from iso_core.t_source_module
--where moduleinstanceid=@si_instanceid

--exec [iso_core].[spe_source_item_import] @tvp_sourceid = @tvp_sourceid

Execute iso_bespoke.sp_BI_Event_Logger  @eventName = N'SP_DataLoadIntoIsometrix_Employees',@position = N'end'
END --Proc

