-- Show the stack limit only for the primary item in a native tooltip.
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    if tooltip:IsForbidden() or not tooltip.GetPrimaryTooltipData then return end
    if tooltip:GetPrimaryTooltipData() ~= data or issecretvalue(data.id) then return end
    if type(data.id) ~= "number" or data.id <= 0 then return end

    local limit = C_Item.GetItemMaxStackSizeByID(data.id)
    if not issecretvalue(limit) and limit and limit > 1 then
        tooltip:AddDoubleLine("Max stack", tostring(limit), 1, 0.82, 0, 1, 1, 1)
    end
end)
