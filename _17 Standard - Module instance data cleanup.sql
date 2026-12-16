declare 
	@TvpInstance iso_core.tt_instanceid 
	,@sessionuserid uniqueidentifier = (
		SELECT  id
		FROM iso_core.t_user
		WHERE username = 'isometrixsystem') 
	,@sessionid uniqueidentifier = (
		SELECT  top 1 s.id
		FROM iso_core.t_session s
		INNER JOIN iso_core.t_login l
		INNER JOIN iso_core.t_user u
		ON u.id = l.userid
		ON l.id = s.loginid
		WHERE u.username = 'isometrixsystem' ORDER BY s.sq desc)

INSERT INTO @TvpInstance ([id]) values ('E5C2E781-04CE-43C6-B811-9C598103A3FC') , ('0FC15E2A-6BD3-4448-B6BB-9B48DC57C17C') , ('42B5A13A-DE28-4A67-BA05-A1E487D9B59E') 

exec iso_clean.CleanupModuleData @SessionUserId = @sessionuserid , @SessionId = @sessionid , @ProxyUserId = null , @TvpInstance = @TvpInstance