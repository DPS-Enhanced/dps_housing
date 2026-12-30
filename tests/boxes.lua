-- lua5.4 tests/boxes.lua server/boxes.lua   from the resource folder
-- the boxes: who may unpack what, once each, and prices never from the player's game
local db, nextId, H, X = {}, 0, {}, {}
Config = { AccessCanEditFurniture = true, Notify='n', Inventory='i', Shells={ s={} }, Furnitures = {
 { items={ {object='box',price=0,label='Storage',type='storage',max=2} } }, { items={ {object='door1',price=300,label='Door',type='door'},{object='sofa',price=9,label='Sofa'} } } } }
local told={}
Framework={ n={Notify=function(_,t) told[#told+1]=t end}, i={RegisterInventory=function() end}, ox={SendLog=function() end} }
CreateThread=function() end TriggerClientEvent=function() end
RegisterNetEvent=function(n,f) H[n]=f end AddEventHandler=function() end
exports=setmetatable({},{__call=function(_,n,f) X[n]=f end})
lib={callback={register=function(n,f) H[n]=f end}}
local realtype=type
GetCitizenid=function(s) return ({'A','B','C'})[s] end
local land={}
DpsLandlordOf=function(id) return land[id] end DpsSoldFurnished=function() return false end
MySQL={ query={await=function(q,p) local o={} if q:find('SELECT') then for _,r in ipairs(db) do if r.property_id==p[1] or r.citizenid==p[2] then o[#o+1]=r end end end return o end},
 transaction={await=function(qs) for _,q in ipairs(qs) do nextId=nextId+1 db[#db+1]={id=nextId,citizenid=q.values[1],property_id=q.values[2],object=q.values[3],label=q.values[4]} end return true end},
 update={await=function(_,p) for i,r in ipairs(db) do if r.id==p[1] then table.remove(db,i) return 1 end end return 0 end},
 scalar={await=function() return #db end} }
PropertiesTable={}
local function home(id,owner,keys) PropertiesTable[id]={ property_id=id, propertyData={property_id=id,owner=owner,has_access=keys or {},furnitures={},shell='s',street='St'},
 CheckForAccess=function(self,c) if self.propertyData.owner==c then return true end for _,k in ipairs(self.propertyData.has_access) do if k==c then return true end end return false end,
 UpdateFurnitures=function(self,l) self.propertyData.furnitures=l end } return PropertiesTable[id] end
local h1=home('1','A',{'B'}) local h2=home('2','B')
dofile(arg[1])
local bad=0 local function ck(n,ok) if not ok then bad=bad+1 end print((ok and 'ok   ' or 'FAIL ')..n) end
local P={x=1,y=1,z=1}
local function it(o,t) return {object=o,position=P,rotation=P,type=t,price=0,label='cheat'} end
local function run(s,n,...) source=s H[n](...) end
local place,pack='dps_housing:placeFurniture','ps-housing:server:removeFurniture'
run(1,place,'1',{it('sofa')}) ck('nothing for free', #h1.propertyData.furnitures==0)
ck('stranger cannot send', X.AddExternalFurnitures(3,'1',{{object='sofa'}})==false)
ck('key holder can send', X.AddExternalFurnitures(2,'1',{{object='sofa',label='Sofa'}})==true)
ck('homes: own first', X.FurnitureHomes(2)[1].id=='2' and #X.FurnitureHomes(2)==2 and #X.FurnitureHomes(3)==0)
run(3,place,'1',{it('sofa')}) ck('stranger cannot place', #h1.propertyData.furnitures==0)
run(1,place,'1',{it('sofa'),it('sofa')}) ck('one box, one sofa', #h1.propertyData.furnitures==1 and #db==0 and h1.propertyData.furnitures[1].label=='Sofa')
run(1,pack,'1',h1.propertyData.furnitures[1].id) ck('packed for its buyer', #db==1 and db[1].citizenid=='B' and #h1.propertyData.furnitures==0)
ck('not shown at his other home yet', #H['dps_housing:boxes'](2,'2')==0)
h1.propertyData.has_access={} ck('key gone: box moves with him', #H['dps_housing:boxes'](2,'2')==1 and #H['dps_housing:boxes'](1,'1')==0)
run(2,place,'2',{it('sofa')}) ck('placed at the new home', #h2.propertyData.furnitures==1 and #db==0)
h2.propertyData.owner='C' run(3,pack,'2',h2.propertyData.furnitures[1].id) ck('sold home: goes to the new owner', db[1].citizenid=='C') db={}
land['1']='A' h1.propertyData.owner='C' h1.propertyData.furnitures={{id='x',object='sofa',label='Sofa',by='A'},{id='y',object='sofa',label='Sofa'}}
run(3,pack,'1','x') run(3,pack,'1','y') ck("tenant cannot take the owner's things", db[1].citizenid=='A' and db[2].citizenid=='A' and #H['dps_housing:boxes'](3,'1')==0)
run(3,place,'1',{it('box','storage'),it('box','storage'),it('box','storage')}) ck('two free boxes at most', #h1.propertyData.furnitures==2)
local n=#db run(3,pack,'1',h1.propertyData.furnitures[1].id) ck('free piece just goes', #db==n and #h1.propertyData.furnitures==1)
local id=h1.propertyData.furnitures[1].id
run(3,'ps-housing:server:updateFurniture','1',{id=id,object='safe',type='storage2',position={x=5,y=5,z=5},rotation=P}) local f=h1.propertyData.furnitures[1] ck('moving changes only the spot', f.object=='box' and f.type=='storage' and f.position.x==5)
run(3,'ps-housing:server:updateFurniture','1',{id=id,position={x=0/0,y=5,z=5},rotation=P}) ck('bad number ignored', h1.propertyData.furnitures[1].position.x==5)
run(3,place,'1',{'x'}) run(3,place,'1','x') ck('rubbish ignored', true)
X.AddExternalFurnitures(3,'1',{{object='door1',label='D'}}) run(3,place,'1',{it('door1')}) ck('a door stays a door', h1.propertyData.furnitures[#h1.propertyData.furnitures].type=='door')
print(bad==0 and 'ALL PASS' or bad..' FAILED')
