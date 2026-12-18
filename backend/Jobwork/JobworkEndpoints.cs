using JobworkDispatch.Shared;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace JobworkDispatch.Jobwork;

public static class JobworkEndpoints
{
    /// <summary>OpenAPI document name = "jobwork"</summary>
    public const string DocumentName = "jobwork";

    public static IEndpointRouteBuilder MapJobworkEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/jobwork").WithGroupName(DocumentName);

        group.MapGet("/ping", () => Results.Ok(new { group = DocumentName, sourceApp = SourceApp.Jobwork }));

        return app;
    }
}
