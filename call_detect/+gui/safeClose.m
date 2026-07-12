function safeClose(app)
try, if isfield(app,'listFig') && ishandle(app.listFig), delete(app.listFig); end, catch, end
try, if isfield(app,'chFig')   && ishandle(app.chFig),   delete(app.chFig);   end, catch, end
try, if isfield(app,'mainFig') && ishandle(app.mainFig), delete(app.mainFig); end, catch, end
end