
--														=========================================
--													 			SQL Find Module by SourceID
--														=========================================

/*	=============================================================================================================================================================
	STANDARD:										DEVELOPMENT / TESTING VARIABLE DECLARATIONS & ASSIGNMENTS - START
	=============================================================================================================================================================	*/


declare		
	@SourceId						uniqueidentifier = '7DB8E356-F9D9-4B46-9518-DD96FA8A0D4F'
	,@LanguageId					uniqueidentifier = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'



select 
	[Module name] = mt.name 
from
	iso_core.t_module_definition	m_def
join
	iso_core.t_module_translation	mt on mt.moduleid = m_def.moduleid and mt.languageid = @LanguageId

where
	sourceid = @SourceId

