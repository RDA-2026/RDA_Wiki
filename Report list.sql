select distinct
	m_t.name							as reportModuleName
	,p_t.name							as reportProcessName
	,r_t.name							as reportName
from iso_core.t_report					r 
left join 
	iso_core.t_module_translation		m_t	on m_t.moduleid = r.moduleid and m_t.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
left join 
	iso_core.t_report_translation		r_t on r_t.reportid = r.id and r_t.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
left join 
	iso_core.t_process_translation      p_t on p_t.processid = r.processid and m_t.languageid = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
order by 
	p_t.name asc

	
--select * from iso_core.t_process
-- select * from iso_core.t_report 
-- select * from iso_core.t_report_translation

-- select * from iso_core.t_language



