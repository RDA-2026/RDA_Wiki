/*System term*/
select
  distinct e.termid,
  e.name English,
  d.name Dutch,
  'System term'
from
  iso_core.t_translation e
  left join iso_core.t_translation d on e.termid = d.termid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.name;

/*System term*/
/*moduledefinition_translation*/
select
  e.moduledefinitionid,
  e.label English,
  d.label Dutch,
  tr.name,
  'Module Definition Translation'
from
  iso_core.t_module_definition_translation e
  left join iso_core.t_module_definition_translation d on e.moduledefinitionid = d.moduledefinitionid
  left join iso_core.t_module_definition md on e.moduledefinitionid = md.id
  join iso_core.t_module_translation tr on md.moduleid = tr.moduleid
where
  tr.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  tr.name,
  e.label;

select
  e.moduledefinitionid,
  e.tooltip English,
  d.tooltip Dutch,
  tr.name,
  'Module Definition Translation tooltip'
from
  iso_core.t_module_definition_translation e
  left join iso_core.t_module_definition_translation d on e.moduledefinitionid = d.moduledefinitionid
  left join iso_core.t_module_definition md on e.moduledefinitionid = md.id
  join iso_core.t_module_translation tr on md.moduleid = tr.moduleid
where
  tr.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4' tr.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.tooltip is not null
order by
  tr.name,
  e.tooltip;

/*moduledefinition_translation*/
/*moduleinstance_translation*/
select
  e.moduleinstanceid,
  e.name English,
  d.name Dutch,
  tr.name,
  'Module instance translation'
from
  iso_core.t_module_instance_translation e
  left join iso_core.t_module_instance_translation d on e.moduleinstanceid = d.moduleinstanceid
  left join iso_core.t_module_instance_translation tr on e.moduleinstanceid = tr.moduleinstanceid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and tr.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
order by
  tr.name,
  e.name;

/*moduleinstance_translation*/
/*module translation*/
select
  *
from
  iso_core.t_module_translation
where
  name like 'besparing%'
select
  e.moduleid,
  e.name English,
  d.name Dutch,
  tr.name,
  'Module translation'
from
  iso_core.t_module_translation e
  left join iso_core.t_module_translation d on e.moduleid = d.moduleid
  left join iso_core.t_module_translation tr on e.moduleid = tr.moduleid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and tr.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
order by
  tr.name,
  e.name;

/*module translation*/
/*checklist group translation*/
select
  e.checklistgroupid,
  e.name English,
  d.name Dutch,
  '',
  'Checklist group'
from
  iso_core.t_checklist_group_translation e
  left join iso_core.t_checklist_group_translation d on e.checklistgroupid = d.checklistgroupid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.name;

/*checklist group translation*/
/*checklist question translation*/
--item--> section-->group-->question
select
  e.checklistquestionid,
  e.question English,
  d.question Dutch,
  '',
  'Checklist question'
from
  iso_core.t_checklist_question_translation e
  left join iso_core.t_checklist_question_translation d on e.checklistquestionid = d.checklistquestionid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.question;

select
  e.checklistquestionid,
  e.Comment English,
  d.Comment Dutch,
  '',
  'Checklist question comment'
from
  iso_core.t_checklist_question_translation e
  left join iso_core.t_checklist_question_translation d on e.checklistquestionid = d.checklistquestionid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.Comment is not null
order by
  e.Comment;

/*checklist question translation*/
/*checklist section translation*/
select
  e.checklistsectionid,
  e.name English,
  d.name Dutch,
  '',
  'Checklist section'
from
  iso_core.t_checklist_section_translation e
  left join iso_core.t_checklist_section_translation d on e.checklistsectionid = d.checklistsectionid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.name;

/*checklist section translation*/
/*interface section translation*/
select
  e.interfacesectionid,
  e.name English,
  d.name Dutch,
  '',
  'Interface section'
from
  iso_core.t_interface_section_translation e
  left join iso_core.t_interface_section_translation d on e.interfacesectionid = d.interfacesectionid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*interface section translation*/
/*module process translation*/
select
  e.processflowid,
  e.name English,
  d.name Dutch,
  '',
  'Module Process flow name'
from
  iso_core.t_module_process_flow_translation e
  left join iso_core.t_module_process_flow_translation d on e.processflowid = d.processflowid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

select
  e.processflowid,
  e.description English,
  d.description Dutch,
  '',
  'Module Process flow description'
from
  iso_core.t_module_process_flow_translation e
  left join iso_core.t_module_process_flow_translation d on e.processflowid = d.processflowid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.description is not null
order by
  e.description;

/*module process translation*/
/*core process translation*/
select
  e.processid,
  e.name English,
  d.name Dutch,
  '',
  'Core Process translation'
from
  iso_core.t_process_translation e
  left join iso_core.t_process_translation d on e.processid = d.processid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*core process translation*/
/*core source item translation*/
-- select * from  iso_core.t_source_item_translation  where display like 'besparing%'
select
  e.sourceitemid,
  '="' + e.display + '"' English,
  '="' + d.display + '"' Dutch,
  '',
  'Core Source item translation'
from
  iso_core.t_source_item_translation e
  left join iso_core.t_source_item_translation d on e.sourceitemid = d.sourceitemid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.display is not null
order by
  e.display;

/*core source item translation*/
/*core menu translation*/
select
  *
from
  iso_core.t_menu_translation
where
  name like 'besparing%'
select
  e.menuid,
  e.name English,
  d.name Dutch,
  '',
  'Core Source menu translation'
from
  iso_core.t_menu_translation e
  left join iso_core.t_menu_translation d on e.menuid = d.menuid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*core menu translation*/
select
  e.settingvalueid,
  e.value_nvarchar English,
  d.value_nvarchar Dutch,
  '',
  'Setting value translation'
from
  iso_core.t_setting_value_translation e
  left join iso_core.t_setting_value_translation d on e.settingvalueid = d.settingvalueid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.value_nvarchar;

/*setting value translation*/
/*view translation*/
select
  e.viewid,
  e.name English,
  d.name Dutch,
  '',
  'View translation'
from
  iso_core.t_view_translation e
  left join iso_core.t_view_translation d on e.viewid = d.viewid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.name;

/*view translation*/
/*interface translation*/
select
  e.interfaceid,
  e.name English,
  d.name Dutch,
  '',
  'Interface translation'
from
  [iso_core].[t_interface_translation] e
  left join [iso_core].[t_interface_translation] d on e.interfaceid = d.interfaceid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
order by
  e.name;

/*interface translation*/
/*checklist item*/
select
  *
from
  [iso_core].[t_checklist_item_translation]
select
  e.checklistitemid,
  e.coverpage English,
  d.coverpage Dutch,
  '',
  'Checklist item coverpage translation'
from
  [iso_core].[t_checklist_item_translation] e
  left join [iso_core].[t_checklist_item_translation] d on e.checklistitemid = d.checklistitemid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.coverpage is not null
order by
  e.coverpage;

select
  e.checklistitemid,
  e.endpage English,
  d.endpage Dutch,
  '',
  'Checklist item endpage translation'
from
  [iso_core].[t_checklist_item_translation] e
  left join [iso_core].[t_checklist_item_translation] d on e.checklistitemid = d.checklistitemid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.endpage is not null
order by
  e.endpage;

/*checklist item*/
/*checklist support info item*/
select
  e.checklistsupportinfoid,
  e.label English,
  d.label Dutch,
  '',
  'Checklist support info translation'
from
  [iso_core].[t_checklist_supportinfo_translation] e
  left join [iso_core].[t_checklist_supportinfo_translation] d on e.checklistsupportinfoid = d.checklistsupportinfoid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.label is not null
order by
  e.label;

/*checklist support info item*/
/*level */
select
  e.levelid,
  e.name English,
  d.name Dutch,
  '',
  'Level translation'
from
  [iso_core].[t_level_translation] e
  left join [iso_core].[t_level_translation] d on e.levelid = d.levelid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*level*/
/*notification*/
select
  *
from
  [iso_core].[t_notification_translation]
select
  e.notificationid,
  e.name English,
  d.name Dutch,
  '',
  'Notification translation name'
from
  [iso_core].[t_notification_translation] e
  left join [iso_core].[t_notification_translation] d on e.notificationid = d.notificationid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

select
  e.notificationid,
  e.subject English,
  d.subject Dutch,
  '',
  'Notification translation subject'
from
  [iso_core].[t_notification_translation] e
  left join [iso_core].[t_notification_translation] d on e.notificationid = d.notificationid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.subject is not null
order by
  e.subject;

select
  e.notificationid,
  e.body English,
  d.body Dutch,
  '',
  'Notification translation body'
from
  [iso_core].[t_notification_translation] e
  left join [iso_core].[t_notification_translation] d on e.notificationid = d.notificationid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.body is not null
order by
  e.body;

/*notification*/
/*ownership*/
select
  e.ownershipruleid,
  e.name English,
  d.name Dutch,
  '',
  'Ownership rule'
from
  [iso_core].[t_ownership_rule_translation] e
  left join [iso_core].[t_ownership_rule_translation] d on e.ownershipruleid = d.ownershipruleid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*ownership*/
/*report*/
select
  *
from
  [iso_core].[t_report_translation]
select
  e.reportid,
  e.name English,
  d.name Dutch,
  '',
  'Report translation name'
from
  [iso_core].[t_report_translation] e
  left join [iso_core].[t_report_translation] d on e.reportid = d.reportid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*report*/
/*schedule*/
select
  *
from
  [iso_core].[t_schedule_translation]
select
  e.scheduleid,
  e.name English,
  d.name Dutch,
  '',
  'Schedule translation'
from
  [iso_core].[t_schedule_translation] e
  left join [iso_core].[t_schedule_translation] d on e.scheduleid = d.scheduleid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*schedule*/
/*source*/
select
  e.sourceid,
  '="' + e.name + '"' English,
  '="' + d.name + '"' Dutch,
  '',
  'Source translation'
from
  [iso_core].[t_source_translation] e
  left join [iso_core].[t_source_translation] d on e.sourceid = d.sourceid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*source*/
/*solution*/
select
  e.solutionid,
  '="' + e.name + '"' English,
  '="' + d.name + '"' Dutch,
  '',
  'Solution translation'
from
  [iso_core].[t_solution_translation] e
  left join [iso_core].[t_solution_translation] d on e.solutionid = d.solutionid
where
  e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
  and d.languageid = '6F51168F-7D10-4DF8-A933-F07D612FCCB9'
  and e.name is not null
order by
  e.name;

/*solution*/
select
  top 10 *
from
  iso_trans.t_module
  /*module data translation*/
select
  e.moduledataid,
  e.value_nvarchar English,
  d.value_nvarchar Spanish,
  tr.name,
  'Moduledata translation'
from
  iso_trans.t_module_data_translation e
  left join iso_trans.t_module_data_translation d on e.moduledataid = d.moduledataid
  and d.languageid = 'A818B379-11B8-4553-A97A-45A64220118C'
  left join iso_trans.t_module_data dat on e.moduledataid = dat.id
  left join iso_trans.t_module m on dat.recordid = m.id
  left join iso_core.t_module_translation tr on tr.moduleid = m.moduleid
  and tr.languageid = 'A818B379-11B8-4553-A97A-45A64220118C'
where
  --e.languageid='A50A7F35-56F8-451E-82D9-946BD9ADEDB4'  
  --and 
  m.moduleid in ('7AF03DAA-FD6E-4A46-894B-465A2B68E835') --and e.value_nvarchar=d.value_nvarchar and try_convert(uniqueidentifier,d.value_nvarchar)is null 
order by
  e.value_nvarchar;

select
  md.id as termid,
  md.value_nvarchar English,
  null as Spanish,
  'Moduledata translation'
from
  iso_trans.t_module m
  inner join iso_trans.t_module_data md on m.id = md.recordid
  and moduledefinitionid = 'A5CCDF12-A480-4E71-8001-2351D808A34B'
  left join iso_trans.t_module_data_translation e on md.id = e.moduledataid
  and e.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
where
  m.moduleid = '7AF03DAA-FD6E-4A46-894B-465A2B68E835'