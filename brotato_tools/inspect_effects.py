from tres_parse import parse_tres,E
r=parse_tres('res://items/all/00_base_game/acid/acid_data.tres')
print('effects refs',r['props']['effects']); print('ext',r['ext'][3])
for i in range(1,4):
 e=parse_tres(r['ext'][{1:3,2:5,3:6}[i]]['path']); print(i,e['path'],e['props'])
r2=parse_tres('res://items/characters/apprentice/apprentice_data.tres'); print('app effects',r2['props']['effects']); print('starting weapons first',r2['props']['starting_weapons'][:4]); print('starting item',r2['props']['starting_items'][:4],'tags',r2['props']['tags'],'wanted',r2['props']['wanted_tags'])
for i,x in enumerate(r2['props']['effects']): print('e',i,x,r2['ext'][x[1]]['path']); print(parse_tres(r2['ext'][x[1]]['path'])['props'])