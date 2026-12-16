--::  password is:   !Impala@1

UPDATE tblUserPassword
SET	 [Password]	= 'F575A30424875484290E8AEA52CBC6A61AC4D4C1'
	,DateModified	= GETDATE()
	,ModifyUserID	= 263
	
WHERE	UserID		= 263

UPDATE	 tblUser 
SET	 

[Password]	= 'F575A30424875484290E8AEA52CBC6A61AC4D4C1'
,DateModified	= GETDATE()
,FailedAttempts = 0
	,AutoLocked	= NULL
	,AutoLockedDate = NULL
	,PasswordChangeEnforced = NULL
WHERE	 UserID		= 263