
/*

Created By				: JJ Prinsloo

Date					: 2019/09/18
Funtion					: SCRIPT: Delete user from IsoMetrix (Not deactivate)
Supporting Documents	: -
 
Deployment Site			: N/A

EventName				: SS_OD_CreateMapPointFromLocations_NorthingsEastings
Execution				: On Demand (Do not use as IsoMetrix Event) 

----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				Change Code				Modified By				Reason for modification
----------------------------------------------------------------------------------------------------------------------------------------------------------
2019/09/18				0001					JJ Prinsloo				Created Script

----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------


----------------------------------------------------------------------------------------------------------------------------------------------------------
NOTES
----------------------------------------------------------------------------------------------------------------------------------------------------------
2019/09/18				This script was developed to completely delete all users with a specific email address and move the deleted users transactional
						and audit data to a different user id. This script in part uses an outdated version of the core proc iso_clean.spd_cleanup_user.
						Additional manual table deletes have been added due to the core proc being updated.

						IMPORTANT
						1.	All users with the @userToRemove_EmailAddress email address specified in the configuration variables below will be deleted.
						2.	You might have to adjust the session info.
						3.	The script might fail with other reference constraints. In this case, a manual delete will have to be added to delete the 
							data from the script associated with the particular user.
						4.	Keep any eye on this script while running it. The script can take some time and utilize a lot of resources due to all the 
							deletes in the core stored procedure.
						5.	ALWAYS backup your database before running scripts such as these.
----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------

*/

/*****************************************************************************************************/
/*****************************************************************************************************/
/****************************************** CONFIGURE HERE *******************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/

/*
CONFIGURE THE EMAIL ADDRESS. ALL USERS ACCOUNTS WHICH HAVE THIS EMAIL ADDRESS WILL BE DELETED. 
THERE COULD BE MULTIPLE:
*/

declare @userToRemove_EmailAddress						nvarchar(max)			= 'EMAIL@ADDRESS.HERE'

/*
BEFORE THE USER IS DELETED, ALL TRANSACTIONAL AND AUDIT DATA WHICH IS ASSOCIATED WITH THE USER BEING 
DELETED, WILL BE UPDATED TO BELONG TO THE BELOW CONFIGURED USER ID
*/

declare @ReplaceTransactionDataWithUserID				uniqueidentifier		= 'NEW USER ID HERE'

/*
//Use the below query to find a valid replacement UserID for the @ReplaceTransactionDataWithUserID 
//paramater above:

select u.id as UserID, username as Username, email as Email, l.dt LoginDate
from iso_core.t_user u
inner join iso_core.t_login l on l.userid = u.id
where u.state_visible_id = '7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
order by l.dt desc

*/

/*****************************************************************************************************/
/***************************************** END CONFIGURATION *****************************************/
/*****************************************************************************************************/



/*****************************************************************************************************/
/*****************************************************************************************************/
/******************************************* Session Info ********************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/

declare @Xml								Xml

Select
	@Xml									= N'<iso sessionuserid="A0F23DB3-E96A-4E31-9C0A-B411663FCCA0" sessionid="E2BBEB01-75B3-425E-B032-5143B5819AA6" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4"></iso>'

declare @sessionid							UniqueIdentifier	
declare @sessionuserid						UniqueIdentifier
declare @proxyuserid						UniqueIdentifier
declare @languageid							UniqueIdentifier
	
Select   
	@sessionuserid							= (Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f),
	@sessionid								= (Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f),
	@proxyuserid							= (Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f),
	@languageid								= (Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f)
From     
	@xml.nodes(N'//iso') x(d);

/*****************************************************************************************************/
/***************************************** End Session Info ******************************************/
/*****************************************************************************************************/

declare @CleanupXML xml

declare @CleanupUsers as table
(
	RowID			int identity(1,1),
	UserID			uniqueidentifier
)

insert into @CleanupUsers(UserID)
select 
	id 
from 
	iso_core.t_user
where 
	email = @userToRemove_EmailAddress

declare @curUserRow		int					= (select min(RowID) from @CleanupUsers)
declare @maxUserRow		int					= (select max(RowID) from @CleanupUsers)

declare @curUserID		uniqueidentifier

while @curUserRow <= @maxUserRow
begin

	set @curUserID = (select UserID from @CleanupUsers where RowID = @curUserRow)

	select @CleanupXML = 
		concat('<iso sessionuserid="', convert(nvarchar(max), @sessionuserid), '" sessionid="',convert(nvarchar(max), @sessionid),'" >
		        <user delete_all="" >
		                <item id="',convert(nvarchar(max), @curUserID),'" />
		                <replace id="',convert(nvarchar(max), @ReplaceTransactionDataWithUserID),'" />
		        </user>
		</iso>')
	
	begin tran
		
		delete from 
			iso_core.t_interface_section_translation
		where
			interfacesectionid in
			(
				select
					id
				from 
					iso_core.t_interface_section 
				where 
					interfacegroupid in 
					(
						select id from iso_core.t_interface_group where userid = @curUserID
					)
			)
		
		delete from 
			iso_core.t_system_map
		where
			interfacesectionid in
			(
				select
					id
				from 
					iso_core.t_interface_section 
				where 
					interfacegroupid in 
					(
						select id from iso_core.t_interface_group where userid = @curUserID
					)
			)
		
		delete from 
			iso_core.t_interface_section 
		where 
			interfacegroupid in 
			(
				select id from iso_core.t_interface_group where userid = @curUserID
			)
		
		delete from iso_core.t_interface_group where userid = @curUserID

		delete from 
			iso_core.t_user_definition_translation
		where
			userdefinitionid in
			(
				select 
					id 
				from 
					iso_core.t_user_definition 
				where 
					userid = @curUserID
			)
		
		delete from 
			iso_core.t_user_definition 
		where 
			userid = @curUserID

		delete from iso_core.t_ownership_rule_user where userid = @curUserID

		exec iso_clean.spd_cleanup_user @CleanupXML

		print(convert(nvarchar(max), @curUserRow) + ' of ' + convert(nvarchar(max), @maxUserRow) + ' successfully deleted')
	commit tran

	set @curUserRow = @curUserRow + 1
end