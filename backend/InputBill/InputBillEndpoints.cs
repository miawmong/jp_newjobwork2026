using JobworkDispatch.Shared;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace JobworkDispatch.InputBill;

public static class InputBillEndpoints
{
    /// <summary>OpenAPI document name = "inputbill"</summary>
    public const string DocumentName = "inputbill";

    public static IEndpointRouteBuilder MapInputBillEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/inputbill").WithGroupName(DocumentName);

        group.MapGet("/ping", () => Results.Ok(new { group = DocumentName, sourceApp = SourceApp.InputBill }));

        return app;
    }
}
